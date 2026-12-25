#version 430
// SnyderX - ripples, step 1 of 2: waves pull on their neighbours, moving boats leave foam (A -> B).
layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;
const ivec3 workGroups = ivec3(32, 32, 1);
#include "/lib/common.glsl"
#define VOXEL_SAMPLER
#include "/lib/ripples.glsl"
uniform sampler2D ripple_sampler_a;
uniform usampler2D hull_sampler;
layout(rgba16f) uniform writeonly image2D ripple_img_b;
uniform float frameTime;

// Is a boat here, and is it afloat?
float hullAt(ivec2 rel) {
    uint u = texelFetch(hull_sampler, ripWrap(ripBase() + rel), 0).r;
    if (u == 0u) return 0.0;
    int y = 8191 - int(u) - 1024;
    ivec2 block = ivec2(floor(vec2(rel) / RIP_CELLS));
    ivec3 v = ivec3(block.x, y - cameraPositionInt.y, block.y) + VOXEL_HALF;
    return voxelId(readVoxel(v)) == ID_WATER || voxelId(readVoxel(v - ivec3(0, 1, 0))) == ID_WATER ? 1.0 : 0.0;
}
vec4 at(ivec2 c) { return texelFetch(ripple_sampler_a, ripWrap(c), 0); }

void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    ivec2 cam = ivec2(floor(cameraPositionFract.xz * RIP_CELLS));
    ivec2 rel = ripWrap(p - ripBase() - cam + RIP / 2) - RIP / 2 + cam;          // cells from the corner of the camera's block
    vec4 s = at(p);
    float hull = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) hull += hullAt(rel + ivec2(x, y));
    hull = smoothstep(0.0, 0.5, hull / 9.0);
    vec4 l = at(p + ivec2(1, 0)) + at(p - ivec2(1, 0)) + at(p + ivec2(0, 1)) + at(p - ivec2(0, 1));
    vec4 d = at(p + ivec2(1, 1)) + at(p + ivec2(-1, 1)) + at(p + ivec2(1, -1)) + at(p + ivec2(-1, -1));
    vec2 lap = (4.0 * l.rg + d.rg - 20.0 * s.rg) / 6.0;
    float dt = min(frameTime, 0.024);
    const float speed = 3.0;                                                      // blocks per second
    s.g += lap.r * sq(speed * RIP_CELLS) * dt + lap.g * min(dt * 6.0, 0.15);
    s.g *= exp(-dt * 0.45);
    s.b = s.b * exp(-dt * 0.80) + max(abs(hull - s.a) - 0.05, 0.0) * 0.50;
    s.b = min(mix(s.b, (l.b + d.b) / 8.0, min(dt * 2.5, 0.2)), 1.3);              // foam spreads a little
    s.a = hull;
    imageStore(ripple_img_b, p, s);
}
