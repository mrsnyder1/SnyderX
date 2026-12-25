// SnyderX - the dark forest: moonlit blue mist between black trunks, drifting wisps, moss with small blue flowers,
// and here and there a warm ember on the ground. WOOD is 0 outside the biome and fades in when you walk into it.
#ifndef WOOD_GLSL
#define WOOD_GLSL
#include "/lib/common.glsl"

// The grass of the biome has a green of its own (the game mixes it with a fixed dark tone).
float woodTint(vec3 tint) { return DARK_FOREST > 0.0 ? smoothstep(0.080, 0.025, length(tint - vec3(0.314, 0.478, 0.196))) : 0.0; }
// Moss: olive on the humps, cool and dark in between. sRGB.
vec3 woodGround(vec3 c, vec3 wp) {
    float a = valueNoise(wp.xz / 4.5 + 13.0) * 0.65 + valueNoise(wp.xz / 1.3 + 5.0) * 0.35;
    vec3 t = mix(vec3(0.17, 0.36, 0.35), vec3(0.42, 0.52, 0.21), smoothstep(0.40, 0.68, a));
    return saturate(t * (0.18 + 1.55 * luminance(c)));
}

#ifndef VOXY_PATCH
uniform float woodDim;
#define WOOD (woodDim * min(DARK_FOREST, 1.0) * float(HAS_SKY))

// How open the sky above the camera is: under the trees the mist is thick, above them the view stays clear.
float woodMistAmount(float eyeSky) { return WOOD * smoothstep(0.02, 0.35, eyeSky) * mix(0.03, 1.0, smoothstep(1.0, 0.90, eyeSky)); }
// Thickness of the mist per block. h: height above the eye.
float woodMist(vec3 wp, float h, float dist, float time) {
    float n = valueNoise3(wp * vec3(0.065, 0.13, 0.065) + vec3(time * 0.10, -time * 0.02, time * 0.06));
    return 0.062 * smoothstep(3.0, 24.0, dist) * exp(-max(h + 1.0, 0.0) / 11.0) * (0.35 + 1.3 * n) + 0.007 * smoothstep(5.0, 24.0, dist);
}

// Small blue flowers in the moss, drawn in the pixels of the block texture. Returns their colour, a = how much.
vec4 woodFlowers(vec3 wp, float dist, out float heart) {
    heart = 0.0;
    vec2 px = floor(wp.xz * 16.0), cell = floor(px / 6.0), f = px - cell * 6.0 - 1.0;
    float patchy = valueNoise(wp.xz / 5.0 + 31.0) * 0.7 + valueNoise(wp.xz / 1.6 + 3.0) * 0.3, h = hash12(mod(cell, 4096.0));
    float dens = 0.80 * smoothstep(0.42, 0.74, patchy);
    if (h > dens) return vec4(0.0);
    f -= floor(hash22(mod(cell, 4096.0) + 3.0) * 3.99);
    float d = abs(f.x) + abs(f.y);
    if (d > 1.5) return vec4(0.0);
    heart = d < 0.5 ? 1.0 : 0.0;
    vec3 c = mix(vec3(0.10, 0.17, 1.00), vec3(0.30, 0.16, 1.00), hash12(mod(cell, 4096.0) + 17.0));
    return vec4(mix(c, vec3(0.42, 0.62, 1.0), heart), smoothstep(90.0, 45.0, dist));
}

// Embers: a spark on the ground with a pool of warm light around it. rgb: light arriving here; core: the spark itself.
vec3 woodEmbers(vec3 wp, float pix, float time, out vec3 core) {
    const float S = 9.0;
    core = vec3(0.0);
    vec3 sum = vec3(0.0);
    vec2 q = wp.xz / S, cell = floor(q);
    vec2 r = hash22(mod(cell, 4096.0) + 71.0);
    if (hash12(mod(cell, 4096.0) + 23.0) < 0.42) {
        vec2 d = (q - cell - 0.28 - 0.44 * r) * S;
        float flick = 0.80 + 0.20 * sin(time * (2.3 + r.x) + r.y * 40.0) * sin(time * 3.7 + r.x * 60.0), d2 = dot(d, d);
        sum = vec3(1.0, 0.36, 0.07) * exp(-d2 * 1.6) * 2.0 * flick;
        for (int i = 0; i < 3; i++) {
            vec2 o = d + (hash22(cell + float(i) * 7.0) - 0.5) * (i == 0 ? 0.0 : 1.3);
            float s = i == 0 ? 0.075 : 0.040, w = max(s, pix);
            core += vec3(1.0, 0.50, 0.14) * exp(-dot(o, o) / (w * w)) * sq(s / w) * (i == 0 ? 7.0 : 3.5) * flick;
        }
    }
    return sum;
}

// One layer of cells along a ray. origin: where the ray starts, split into whole blocks and the rest.
#define WOOD_WALK(SIZE) \
    vec3 at = vec3(baseInt - ivec3(floor(vec3(baseInt) / SIZE)) * int(SIZE)) + baseFract; \
    ivec3 base = ivec3(floor(vec3(baseInt) / SIZE)); \
    ivec3 cell = ivec3(floor(at / SIZE)), stp = ivec3(sign(dir)); \
    vec3 inv = 1.0 / max(abs(dir), vec3(1e-5)); \
    vec3 side = (vec3(cell) + max(vec3(stp), 0.0)) * SIZE - at; \
    side = abs(side) * inv; \
    vec3 delta = SIZE * inv; \
    float t0 = 0.0;
#define WOOD_STEP \
    { vec3 m = step(side.xyz, side.yzx) * step(side.xyz, side.zxy); if (m.x + m.y + m.z < 0.5) m = vec3(1.0, 0.0, 0.0); \
      t0 = dot(side, m); side += m * delta; cell += ivec3(m) * stp; }

vec3 woodHash(ivec3 c) { vec3 p = vec3(c & 1023); return vec3(hash13(p + 1.7), hash13(p + 41.9), hash13(p + 83.3)); }

// Wisps: pale blue lights. The small ones hang in the air like dust, the large ones wander slowly.
vec3 woodWisps(ivec3 baseInt, vec3 baseFract, vec3 dir, float maxDist, float pix, float time, int steps, bool large, vec3 tintA, vec3 tintB) {
    float S = large ? 6.5 : 2.5;
    WOOD_WALK(S)
    vec3 sum = vec3(0.0);
    float far = float(steps) * S;
    for (int i = 0; i < steps && t0 < maxDist; i++) {
        vec3 h = woodHash(base + cell + (large ? 300 : 500));
        if (h.z < (large ? 0.72 : 0.55)) {
            float ph = h.z * 80.0;
            vec3 p = (vec3(cell) + 0.30 + 0.40 * vec3(h.xy, fract(h.z * 41.0))) * S - at
                   + (large ? 1.3 : 0.4) * vec3(sin(time * (0.16 + 0.2 * h.x) + ph), 0.7 * sin(time * (0.24 + 0.2 * h.y) + ph * 1.7), cos(time * (0.14 + 0.2 * h.y) + ph));
            float along = dot(p, dir);
            if (along > 0.6 && along < maxDist) {
                float d2 = dot(p, p) - along * along;
                float r = large ? 0.050 + 0.075 * h.x * h.x : 0.014 + 0.014 * h.x, w = max(r, pix * along * 0.8);
                float glow = exp(-d2 / (w * w)) * sq(r / w) * (large ? 6.0 : 3.6);
                if (large) glow += 0.075 / (1.0 + d2 * 26.0) * exp(-d2 * 0.9);
                float blink = large ? 0.75 + 0.25 * sin(time * (0.5 + h.y) + ph) : 0.35 + 0.65 * sq(0.5 + 0.5 * sin(time * (0.7 + h.y) + ph * 3.0));
                sum += mix(tintA, tintB, h.y) * glow * blink * smoothstep(0.6, 2.5, along) * smoothstep(far * 0.75, far * 0.45, along);
            }
        }
        WOOD_STEP
    }
    return sum;
}
#endif
#endif
