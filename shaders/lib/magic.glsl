// SnyderX - the sparkle: coloured points of light scattered over snow, trees and grass at night, and lights that float
// in the air. All of it is drawn from hashes of the world position, so it stays put when you walk around.
#ifndef MAGIC_GLSL
#define MAGIC_GLSL
#include "/lib/common.glsl"

// Christmas light colours: mostly cobalt and cyan, with amber, rose, red and violet in between.
vec3 fairyColor(float h) {
    if (h < 0.30) return vec3(0.16, 0.34, 1.00);
    if (h < 0.44) return vec3(0.16, 0.85, 1.00);
    if (h < 0.60) return vec3(1.00, 0.42, 0.14);
    if (h < 0.72) return vec3(1.00, 0.16, 0.16);
    if (h < 0.84) return vec3(1.00, 0.34, 0.72);
    if (h < 0.93) return vec3(0.62, 0.30, 1.00);
    return vec3(1.00, 0.92, 0.80);
}
vec3 treeColor(float h) {   // decorated spruces: gold and red first
    if (h < 0.42) return vec3(1.00, 0.46, 0.12);
    if (h < 0.68) return vec3(1.00, 0.12, 0.08);
    return fairyColor(fract(h * 7.31));
}

// Points of light on a surface. Cells grow with distance, so far away the lights merge into fewer, never into noise.
vec3 fairyLights(vec3 wp, vec3 n, float dist, float density, bool tree, float time) {
    vec3 a = abs(n);
    vec2 uv = a.y > 0.6 ? wp.xz : a.x > a.z ? wp.zy : wp.xy;
    float plane = floor(dot(wp, step(0.6, a)) * 1.0 + 0.5) * 7.0;
    float lod = max(log2(max(dist, 0.01) / 11.0), 0.0), l0 = floor(lod), f = lod - l0;
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 2; k++) {
        float size = 0.42 * exp2(l0 + float(k));
        vec2 q = uv / size, cell = floor(q);
        float seed = plane + (l0 + float(k)) * 31.0;
        float h = hash12(cell + seed);
        if (h > density) continue;
        vec2 r = hash22(cell + seed + 11.0);
        float d = length(q - cell - 0.25 - r * 0.5);
        float big = 0.10 + 0.13 * r.x * r.y;
        float dotv = smoothstep(big, big * 0.35, d) + 0.25 * exp(-d * d * 40.0);
        float tw = 0.55 + 0.45 * sin(time * (0.7 + 2.0 * r.x) + h / density * 60.0);
        vec3 c = tree ? treeColor(fract(h / density + r.y)) : fairyColor(fract(h / density + r.y));
        sum += c * dotv * tw * (k == 0 ? 1.0 - f : f);
    }
    return sum;
}

// Lights that float in the air: soft discs of different sizes, a few shells of cells along the ray.
vec3 floatingLights(vec3 ro, vec3 dir, float maxDist, float time, float night, float gold) {
    vec3 sum = vec3(0.0);
    float t = 1.6;
    for (int i = 0; i < 9; i++) {
        vec3 p = ro + dir * t;
        float size = 1.2 + t * 0.20;
        vec3 drift = vec3(sin(time * 0.13 + float(i)), time * 0.05, cos(time * 0.11 + float(i) * 2.0)) * 0.4;
        vec3 q = (p + drift) / size, cell = floor(q);
        float h = hash13(cell + float(i) * 19.0);
        if (h < 0.16) {
            vec3 o = vec3(hash13(cell + 1.7), hash13(cell + 4.9), hash13(cell + 8.3)) * 0.5 + 0.25;
            vec3 c = (cell + o) * size - drift - ro;
            float along = dot(c, dir);
            if (along > 0.4 && along < maxDist) {
                float d = length(c - dir * along) / along;            // angle
                float r = (0.0022 + 0.0050 * hash13(cell + 2.2)) * (1.0 + 2.2 / along);
                float disc = smoothstep(r, r * 0.55, d) * 0.55 + exp(-d * d / (r * r) * 1.2) * 0.5;
                float tw = 0.5 + 0.5 * sin(time * (0.5 + 1.2 * o.x) + o.y * 50.0);
                vec3 col = mix(vec3(1.0, 0.72, 0.36) * 0.30 * gold, fairyColor(fract(h * 53.0)), night);
                sum += col * disc * tw * smoothstep(0.4, 2.0, along) * exp(-along * 0.022);
            }
        }
        t *= 1.55;
    }
    return sum;
}
#endif
