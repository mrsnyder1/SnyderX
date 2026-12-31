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
shared vec4 lTile[10][10][10];          // 16 KB LDS cache for 8x8x8 workgroup + 1-voxel halo
uniform ivec3 previousCameraPositionInt;
uniform vec3 sunPosition;
uniform vec3 upPosition;
uniform float frameTimeCounter;

void main() {
    ivec3 v = ivec3(gl_GlobalInvocationID);
#ifdef SHIFT_VOLUME
    ivec3 shift = cameraPositionInt - previousCameraPositionInt;
    if (any(greaterThan(abs(shift), ivec3(32)))) shift = ivec3(100000);
#else
    ivec3 shift = ivec3(0);
#endif
#ifdef WRITE_BRICKS
    if (gl_LocalInvocationIndex == 0u) anySolid = 0u;
#endif
    ivec3 tileBase = ivec3(gl_WorkGroupID) * 8 + shift - ivec3(1);
    for (uint idx = gl_LocalInvocationIndex; idx < 1000u; idx += 512u) {
        int lx = int(idx % 10u);
        int ly = int((idx / 10u) % 10u);
        int lz = int(idx / 100u);
        ivec3 p = tileBase + ivec3(lx, ly, lz);
        lTile[lz][ly][lx] = inVolume(p) ? texelFetch(LIGHT_READ, p, 0) : vec4(0.0);
    }
    uint vox = inVolume(v) ? texelFetch(voxel_sampler, v, 0).r : 0u;
#ifdef WRITE_BRICKS
    if (voxelSolid(vox)) atomicOr(anySolid, 1u);
#endif
    barrier();
#ifdef WRITE_BRICKS
    if (gl_LocalInvocationIndex == 0u) imageStore(brick_img, ivec3(gl_WorkGroupID), uvec4(anySolid));
#endif
    if (!inVolume(v)) return;

    int id = voxelId(vox);
    vec3 emit = vec3(0.0);
#ifdef COLORED_LIGHT
    if (vox != 0u && isEmitter(id)) {
        emit = id == ID_EMIT_LAST ? voxelColor(vox) / max(maxOf(voxelColor(vox)), 0.1) * 1.6 : emitterColor(id);
        if (id == ID_PORTAL_FRAME) emit = rainbow(dot(vec3(v - VOXEL_HALF + cameraPositionInt), vec3(0.11, 0.0, 0.07)) - frameTimeCounter * 0.045) * 0.55 + 0.04;
        if (id == ID_LAVA && IN_NETHER) emit = vec3(1.00, 0.110, 0.014) * 1.70;
        emit *= BLOCKLIGHT_STRENGTH;
    }
    if (vox != 0u && isLiving(id)) {
        vec3 c = voxelColor(vox);
        if (id == ID_FLOWER || id == ID_TALL_FLOWER) c.g = min(c.g, max(c.r, c.b));
        emit = livingTint(id, c, vec3(v - VOXEL_HALF + cameraPositionInt) + 0.5) * 0.16 * LIVING_GLOW * BLOCKLIGHT_STRENGTH;
    }
#endif
    ivec3 lid = ivec3(gl_LocalInvocationID) + ivec3(1);
    vec3 light = vec3(0.0);
    bool blocks = voxelSolid(vox) && !isLeaves(id);
    if (!blocks) {
        vec3 sum = lTile[lid.z][lid.y][lid.x + 1].rgb + lTile[lid.z][lid.y][lid.x - 1].rgb
                 + lTile[lid.z][lid.y + 1][lid.x].rgb + lTile[lid.z][lid.y - 1][lid.x].rgb
                 + lTile[lid.z + 1][lid.y][lid.x].rgb + lTile[lid.z - 1][lid.y][lid.x].rgb;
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
    float shore = 0.0;
    if (vox != 0u && id != ID_WATER && id != ID_LAVA && !isPlant(id)) shore = 1.0;
    else if (vox != 0u) {
        float sMax = max(max(lTile[lid.z][lid.y][lid.x + 1].a, lTile[lid.z][lid.y][lid.x - 1].a),
                         max(lTile[lid.z + 1][lid.y][lid.x].a, lTile[lid.z - 1][lid.y][lid.x].a));
        shore = max(0.0, sMax - 0.1);
#ifdef COLORED_LIGHT
        if (id == ID_WATER && HAS_SKY && shore > 0.62) {
            float night = smoothstep(-0.02, -0.18, dot(normalize(sunPosition), normalize(upPosition)));
            emit += vec3(0.010, 0.130, 1.00) * 0.16 * GLOW_SURF * night * smoothstep(0.6, 0.9, shore);
        }
#endif
    }
    light = blocks ? emit : light + emit;
    imageStore(LIGHT_WRITE, v, vec4(min(light, vec3(64.0)), shore));
}
