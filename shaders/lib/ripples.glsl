// SnyderX - ripples: a small simulation of the water around the camera, stirred by boats.
// A square of RIP x RIP cells, eight to a block, that wraps around: a cell keeps its place in the world while the camera
// moves. Kept per cell: height, speed, foam, and how much of it lies under a boat.
#ifndef RIPPLES_GLSL
#define RIPPLES_GLSL
#include "/lib/voxel.glsl"

const int RIP = 256;
const float RIP_CELLS = 4.0;
const float RIP_REACH = 31.0;

ivec2 ripWrap(ivec2 c) { return c & (RIP - 1); }
vec2 ripFloat(vec2 playerXZ) { return (playerXZ + cameraPositionFract.xz) * RIP_CELLS; }
ivec2 ripBase() { return cameraPositionInt.xz * int(RIP_CELLS); }

#ifdef RIP_SAMPLE
uniform sampler2D ripple_sampler_a;
vec4 ripples(vec3 playerPos, out float inHull) {
    inHull = 0.0;
    float reach = smoothstep(RIP_REACH, RIP_REACH - 5.0, length(playerPos.xz));
    if (reach <= 0.0) return vec4(0.0);
    vec2 p = ripFloat(playerPos.xz) - 0.5, f = fract(p);
    ivec2 b = ripBase() + ivec2(floor(p));
    vec4 s00 = texelFetch(ripple_sampler_a, ripWrap(b), 0);
    vec4 s10 = texelFetch(ripple_sampler_a, ripWrap(b + ivec2(1, 0)), 0);
    vec4 s01 = texelFetch(ripple_sampler_a, ripWrap(b + ivec2(0, 1)), 0);
    vec4 s11 = texelFetch(ripple_sampler_a, ripWrap(b + ivec2(1, 1)), 0);
    vec4 s = mix(mix(s00, s10, f.x), mix(s01, s11, f.x), f.y);
    float sx = mix(s10.r - s00.r, s11.r - s01.r, f.y) * RIP_CELLS;
    float sz = mix(s01.r - s00.r, s11.r - s10.r, f.x) * RIP_CELLS;
    inHull = s.a;
    if (inHull > 0.5) {
        int n = 0;
        ivec2 c0 = ripBase() + ivec2(floor(p + 0.5));
        for (int i = 0; i < 4; i++) {
            float a = TAU * float(i) * 0.25;
            n += int(texelFetch(ripple_sampler_a, ripWrap(c0 + ivec2(vec2(cos(a), sin(a)) * 1.5)), 0).a > 0.5);
        }
        if (n < 3) inHull = 0.0;
    }
    return vec4(sx, sz, s.b, s.r) * reach * BOAT_WAKE;
}
#endif
#endif
