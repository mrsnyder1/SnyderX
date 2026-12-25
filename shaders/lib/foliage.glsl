// SnyderX - trees in crimson bloom, and wind.
#ifndef FOLIAGE_GLSL
#define FOLIAGE_GLSL
#include "/lib/common.glsl"
#include "/lib/wood.glsl"
#include "/lib/jungle.glsl"

// The colour goes by species, so a tree is always one colour from top to bottom. The hue drifts slowly over the land.
vec3 blossom(int id, vec3 c, vec3 wp) {
    if (id == ID_CHERRY) return saturate(mix(vec3(luminance(c)), c, 1.5) * vec3(1.05, 0.86, 0.98));
#if BLOSSOM == 0
    return c;
#else
    if (id != ID_BIRCH && (BLOSSOM == 1 || id != ID_LEAVES)) return c;
    float n = smoothstep(0.25, 0.75, valueNoise(wp.xz / 70.0 + 3.7));
    vec3 t = mix(mix(vec3(1.00, 0.26, 0.40), vec3(1.00, 0.10, 0.15), smoothstep(0.0, 0.5, n)), vec3(1.00, 0.28, 0.10), smoothstep(0.5, 1.0, n));
    float l = pow(saturate(luminance(c) * 1.9), 0.85);
    return saturate(t * l * 1.45 + l * l * 0.12);
#endif
}

vec3 waving(int id, vec3 wp, float midY, float time, float rain, float sky) {
    bool leaves = isLeaves(id);
    if (!leaves && !isPlant(id)) return vec3(0.0);
    if (id == ID_COLUMN || id == ID_KELP) {
        // The offset depends only on the column and, smoothly, on the height: where two blocks meet, both move alike.
        vec2 col = floor(wp.xz);
        float bend = id == ID_KELP ? 0.55 : 0.22;
        float reach = id == ID_KELP ? 0.045 : 0.016 + 0.020 * rain;
        float a = time * (id == ID_KELP ? 0.9 : 1.25) + dot(col, vec2(0.45, 0.35)) - wp.y * bend;
        return vec3(sin(a) + 0.35 * sin(a * 2.1 + 1.0), 0.0, 0.7 * cos(a * 0.83 + 2.0)) * reach;
    }
    float amp = leaves ? 0.035 : 0.075;
    // Plants stand still at the root. midY > 0 below the middle of the block.
    if (id == ID_PLANT || id == ID_FLOWER || id == ID_CORAL) amp *= midY < 0.0 ? 1.0 : 0.0;
    if (id == ID_TALL_PLANT || id == ID_TALL_FLOWER) amp *= 0.5;
    if (id == ID_MUSHROOM) amp = 0.0;
    amp *= (0.6 + 1.2 * rain) * smoothstep(0.3, 0.8, sky);
    float gust = 0.5 + 0.8 * sin(dot(wp.xz, vec2(0.11, 0.07)) - time * 0.9);
    float a = time * 1.7 + dot(wp, vec3(0.9, 0.6, 0.7));
    return vec3(sin(a), leaves ? 0.35 * sin(a * 1.3 + 1.0) : 0.0, cos(a * 0.83 + 2.0)) * amp * (0.5 + gust * 0.7);
}
#endif
