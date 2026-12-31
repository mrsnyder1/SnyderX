// SnyderX - the voxel copy of the world around the camera, and ray tracing through it.
// Each voxel is a uint: bits 0-7 material id, 8-15 red, 16-23 green, 24-30 blue (7 bits), 31 "partial block" (slab, pane,
// torch, plant...). The volume is centred on the camera's block and moves with it.
#ifndef VOXEL_GLSL
#define VOXEL_GLSL

#include "/lib/common.glsl"

const ivec3 VOXEL_DIM = ivec3(VOXEL_W, VOXEL_H, VOXEL_W);
const ivec3 VOXEL_HALF = VOXEL_DIM / 2;

uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;

// Player space (world position minus camera position) to voxel coordinates (float, voxel units).
vec3 playerToVoxel(vec3 p) { return p + cameraPositionFract + vec3(VOXEL_HALF); }
vec3 voxelToPlayer(vec3 v) { return v - cameraPositionFract - vec3(VOXEL_HALF); }
bool inVolume(ivec3 v) { return all(greaterThanEqual(v, ivec3(0))) && all(lessThan(v, VOXEL_DIM)); }
bool inVolume(vec3 v) { return all(greaterThanEqual(v, vec3(0.0))) && all(lessThan(v, vec3(VOXEL_DIM))); }
// 0 inside, 1 at the faces of the volume: used to fade voxel effects out before they end.
float volumeEdgeFade(vec3 v) {
    vec3 d = min(v, vec3(VOXEL_DIM) - v);
    float m = min(min(d.x, d.z), d.y * 2.0);
    return linearStep(0.0, 12.0, m);
}

uint packVoxel(int id, vec3 color, bool partial) {
    uvec3 c = uvec3(clamp(color, 0.0, 1.0) * vec3(255.0, 255.0, 127.0) + 0.5);
    return uint(clamp(id, 0, 255)) | (c.r << 8) | (c.g << 16) | (c.b << 24) | (partial ? 0x80000000u : 0u);
}
int voxelId(uint v) { return int(v & 255u); }
vec3 voxelColor(uint v) { return vec3((v >> 8) & 255u, (v >> 16) & 255u, (v >> 24) & 127u) / vec3(255.0, 255.0, 127.0); }
bool voxelPartial(uint v) { return (v & 0x80000000u) != 0u; }

// Does this voxel stop light and rays? Air, plants and partial blocks let it through; glass tints it.
bool voxelSolid(uint v) {
    if (v == 0u) return false;
    int id = voxelId(v);
    if (isPlant(id) || id == ID_WATER || (id >= ID_GLASS && id <= ID_TINTED) || id == ID_PORTAL) return false;
    if (voxelPartial(v)) return false;
    return true;
}

#ifdef VOXEL_SAMPLER
uniform usampler3D voxel_sampler;
uint readVoxel(ivec3 v) { return inVolume(v) ? texelFetch(voxel_sampler, v, 0).r : 0u; }

uniform usampler3D brick_sampler;      // 0 where a group of 8x8x8 voxels holds nothing solid (lib/floodfill.glsl)

// Amanatides-Woo traversal from a player space origin, with leaps over empty groups of voxels. Returns true on hit; t is
// the distance, hitNormal the face normal, hitVoxel the packed voxel. Rays leaving the volume or longer than maxDist miss.
bool traceVoxels(vec3 origin, vec3 dir, float maxDist, out float t, out vec3 hitNormal, out uint hitVoxel) {
    vec3 p = playerToVoxel(origin);
    ivec3 cell = ivec3(floor(p));
    dir = mix(dir, vec3(1e-6), lessThan(abs(dir), vec3(1e-6)));
    vec3 inv = 1.0 / dir, tDelta = abs(inv), ahead = step(0.0, dir);
    ivec3 stepDir = ivec3(sign(dir));
    vec3 tMax = (vec3(cell) + ahead - p) * inv;
    t = 0.0; hitNormal = vec3(0.0); hitVoxel = 0u;
    if (!inVolume(cell)) return false;
    maxDist = min(maxDist, 48.0);
    for (int i = 0; i < 64; i++) {
        vec3 m;
        ivec3 brick = cell >> 3;
        if (texelFetch(brick_sampler, brick, 0).r == 0u) {
            // Nothing in here: go straight to the first cell behind it.
            vec3 tb = (vec3(brick * 8) + ahead * 8.0 - p) * inv;
            t = min(tb.x, min(tb.y, tb.z));
            if (t > maxDist) return false;
            m = tb.x <= t ? vec3(1, 0, 0) : tb.y <= t ? vec3(0, 1, 0) : vec3(0, 0, 1);
            ivec3 inside = clamp(ivec3(floor(p + dir * t)), brick * 8, brick * 8 + 7);
            ivec3 across = (brick + max(stepDir, ivec3(0))) * 8 + min(stepDir, ivec3(0));
            cell = ivec3(mix(vec3(inside), vec3(across), m));
            tMax = (vec3(cell) + ahead - p) * inv;
        } else {
            m = step(tMax.xyz, tMax.yzx) * step(tMax.xyz, tMax.zxy);
            t = dot(tMax, m) / max(m.x + m.y + m.z, 1.0);
            if (t > maxDist) return false;
            cell += ivec3(m) * stepDir;
            tMax += m * tDelta;
        }
        hitNormal = -m * vec3(stepDir);
        if (!inVolume(cell)) return false;
        uint v = texelFetch(voxel_sampler, cell, 0).r;
        if (voxelSolid(v)) { hitVoxel = v; return true; }
    }
    return false;
}
#endif

#endif
