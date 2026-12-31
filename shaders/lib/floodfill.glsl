// SnyderX - coloured light spreading through the voxel world. Every light source pours its colour into the air
// around it; each step, an air voxel takes the average of its six neighbours, so light flows around corners,
// fades with distance, is absorbed by walls and tinted by stained glass. Two steps run per frame.
#include "/lib/common.glsl"
#define VOXEL_SAMPLER
#include "/lib/voxel.glsl"
#include "/lib/materials.glsl"
#include "/lib/bioglow.glsl"

layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
#if VOXEL_SIZE == 128
const ivec3 workGroups = ivec3(16, 8, 16);
#elif VOXEL_SIZE == 256
const ivec3 workGroups = ivec3(32, 16, 32);
#else
const ivec3 workGroups = ivec3(24, 12, 24);
#endif

#ifdef WRITE_BRICKS
layout(r32ui) uniform writeonly uimage3D brick_img;
shared uint anySolid;
#endif
uniform ivec3 previousCameraPositionInt;
uniform vec3 sunPosition;
uniform vec3 upPosition;
uniform float frameTimeCounter;

vec3 readLight(ivec3 p) {
    if (!inVolume(p)) return vec3(0.0);
    return texelFetch(LIGHT_READ, p, 0).rgb;
}

void main() {
    ivec3 v = ivec3(gl_GlobalInvocationID);
#ifdef WRITE_BRICKS
    if (gl_LocalInvocationIndex == 0u) anySolid = 0u;
    barrier();
    if (voxelSolid(texelFetch(voxel_sampler, v, 0).r)) atomicOr(anySolid, 1u);
    barrier();
    if (gl_LocalInvocationIndex == 0u) imageStore(brick_img, ivec3(gl_WorkGroupID), uvec4(anySolid));
#endif
    if (!inVolume(v)) return;
#ifdef SHIFT_VOLUME
    ivec3 shift = cameraPositionInt - previousCameraPositionInt;
    if (any(greaterThan(abs(shift), ivec3(32)))) shift = ivec3(100000);   // teleported: start over
#else
    ivec3 shift = ivec3(0);
#endif
    uint vox = texelFetch(voxel_sampler, v, 0).r;
    int id = voxelId(vox);
    vec3 emit = vec3(0.0);
#ifdef COLORED_LIGHT
    if (vox != 0u && isEmitter(id)) {
        emit = id == ID_EMIT_LAST ? voxelColor(vox) / max(maxOf(voxelColor(vox)), 0.1) * 1.6 : emitterColor(id);
        if (id == ID_PORTAL_FRAME) emit = rainbow(dot(vec3(v - VOXEL_HALF + cameraPositionInt), vec3(0.11, 0.0, 0.07)) - frameTimeCounter * 0.045) * 0.55 + 0.04;
        if (id == ID_LAVA && IN_NETHER) emit = vec3(1.00, 0.110, 0.014) * 1.70;      // whole seas of it: a deep red glow is plenty
        emit *= BLOCKLIGHT_STRENGTH;
    }
    if (isOre(id)) emit = oreColor(id) * 0.28 * ORE_GLOW * BLOCKLIGHT_STRENGTH;
    // Flowers, mushrooms and corals tint the ground around them.
    if (isLiving(id)) {
        vec3 c = voxelColor(vox);
        if (id == ID_FLOWER || id == ID_TALL_FLOWER) c.g = min(c.g, max(c.r, c.b));       // without the stem
        emit = livingTint(id, c, vec3(v - VOXEL_HALF + cameraPositionInt) + 0.5) * 0.16 * LIVING_GLOW * BLOCKLIGHT_STRENGTH * (isBloom(id) ? FLOWER_GLOW : 1.0);
    }
#endif
    vec3 light = vec3(0.0);
    bool blocks = voxelSolid(vox) && !isLeaves(id);
    if (!blocks) {
        ivec3 o = v + shift;
        vec3 sum = readLight(o + ivec3(1, 0, 0)) + readLight(o - ivec3(1, 0, 0))
                 + readLight(o + ivec3(0, 1, 0)) + readLight(o - ivec3(0, 1, 0))
                 + readLight(o + ivec3(0, 0, 1)) + readLight(o - ivec3(0, 0, 1));
        light = sum * (0.997 / 6.0);
        if (vox != 0u) {
            if (id == ID_STAINED || id == ID_STAINED_PANE) {
                vec3 c = voxelColor(vox);
                light *= mix(vec3(1.0), c / max(maxOf(c), 0.05), 0.8);
            } else if (id == ID_TINTED) light *= 0.15;
            else if (isLeaves(id)) light *= 0.55;
            else if (isPlant(id)) light *= 0.9;
            else if (id == ID_WATER) light *= vec3(0.80, 0.92, 0.95);
        }
    }
    // The alpha channel holds how close the shore is: 1 on land, falling by a tenth per block across the water.
    float shore = 0.0;
    if (vox != 0u && id != ID_WATER && id != ID_LAVA && !isPlant(id)) shore = 1.0;
    else if (vox != 0u) {
        const ivec2 n[8] = ivec2[8](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1), ivec2(1, 1), ivec2(-1, 1), ivec2(1, -1), ivec2(-1, -1));
        ivec3 o2 = v + shift;
        for (int i = 0; i < 8; i++) {
            ivec3 q = o2 + ivec3(n[i].x, 0, n[i].y);
            if (inVolume(q)) shore = max(shore, texelFetch(LIGHT_READ, q, 0).a - (i < 4 ? 0.1 : 0.1414));
        }
#ifdef COLORED_LIGHT
        // Glowing surf lights up the beach at night.
        if (id == ID_WATER && HAS_SKY && shore > 0.62) {
            float night = smoothstep(-0.02, -0.18, dot(normalize(sunPosition), normalize(upPosition)));
            // Not on lakes in caves: look for a roof.
            if (night > 0.0) for (int i = 1; i < 48; i++) {
                ivec3 q = v + ivec3(0, i, 0);
                if (!inVolume(q)) break;
                uint above = texelFetch(voxel_sampler, q, 0).r;
                if (voxelSolid(above) && !isLeaves(voxelId(above))) { night = 0.0; break; }
            }
            emit += vec3(0.010, 0.130, 1.00) * 0.16 * GLOW_SURF * night * smoothstep(0.6, 0.9, shore);
        }
#endif
    }
    // Emitters hold their own colour; partial ones (torches, lanterns) also pass light on.
    light = blocks ? emit : light + emit;
    imageStore(LIGHT_WRITE, v, vec4(min(light, vec3(64.0)), shore));
}
