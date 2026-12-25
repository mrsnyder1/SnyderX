// SnyderX - ripples: a small simulation of the water around the camera, stirred by boats.
// A square of RIP x RIP cells, eight to a block, that wraps around: a cell keeps its place in the world while the camera
// moves. Kept per cell: height, speed, foam, and how much of it lies under a boat.
#ifndef RIPPLES_GLSL
#define RIPPLES_GLSL
#include "/lib/voxel.glsl"

const int RIP = 512;
const float RIP_CELLS = 8.0;
const float RIP_REACH = 31.0;                       // blocks

ivec2 ripWrap(ivec2 c) { return c & (RIP - 1); }
// Player space to cells of the world (whole blocks and the rest apart, so nothing is lost far from the origin).
vec2 ripFloat(vec2 playerXZ) { return (playerXZ + cameraPositionFract.xz) * RIP_CELLS; }
ivec2 ripBase() { return cameraPositionInt.xz * int(RIP_CELLS); }

#ifdef RIP_SAMPLE
uniform sampler2D ripple_sampler_a;
// xy: slope of the surface, z: foam. inHull: how much of this place lies under a boat.
vec4 ripples(vec3 playerPos, out float inHull) {
    inHull = 0.0;
    float reach = smoothstep(RIP_REACH, RIP_REACH - 5.0, length(playerPos.xz));
    if (reach <= 0.0) return vec4(0.0);
    vec2 p = ripFloat(playerPos.xz) - 0.5, f = fract(p);
    ivec2 b = ripBase() + ivec2(floor(p));
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        ivec2 o = ivec2(i & 1, i >> 1), c = b + o;
        float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
        vec4 s = texelFetch(ripple_sampler_a, ripWrap(c), 0);
        float sx = texelFetch(ripple_sampler_a, ripWrap(c + ivec2(1, 0)), 0).r - texelFetch(ripple_sampler_a, ripWrap(c - ivec2(1, 0)), 0).r;
        float sz = texelFetch(ripple_sampler_a, ripWrap(c + ivec2(0, 1)), 0).r - texelFetch(ripple_sampler_a, ripWrap(c - ivec2(0, 1)), 0).r;
        sum += vec4(vec2(sx, sz) * RIP_CELLS * 0.5, s.b, s.r) * w;
        inHull += s.a * w;
    }
    // Only the body of the boat counts, not the thin oars: most of the places around must lie under it too.
    if (inHull > 0.5) {
        int n = 0;
        for (int i = 0; i < 8; i++) {
            float a = TAU * float(i) / 8.0;
            n += int(texelFetch(ripple_sampler_a, ripWrap(ripBase() + ivec2(floor(p + 0.5 + vec2(cos(a), sin(a)) * 2.4))), 0).a > 0.5);
        }
        if (n < 5) inHull = 0.0;
    }
    return sum * reach * BOAT_WAKE;
}
#endif
#endif
