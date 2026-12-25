// SnyderX - the northern lights of cold lands: tall curtains of light that wind across the sky around midnight.
#ifndef AURORA_GLSL
#define AURORA_GLSL
#include "/lib/common.glsl"
#include "/lib/shadowconst.glsl"
uniform float coldDim;          // 1 in a cold biome, fading over some seconds

// They wake up some time after nightfall, are strongest around midnight and are gone well before dawn.
float auroraAmount(vec3 sunDir) {
    if (!HAS_SKY || AURORA <= 0.0) return 0.0;
    return coldDim * smoothstep(0.50, 0.88, -sunDir.y / cos(radians(sunPathRotation)));
}

// How much light stands above this point of the ground plan. rays: the fine pillars inside a curtain.
float auroraCurtain(vec2 p, float time, out float rays) {
    rays = 0.0;
    float parts = smoothstep(0.20, 0.52, valueNoise(p * 0.50 + vec2(-time * 0.010, 60.0)));      // not everywhere at once
    if (parts <= 0.003) return 0.0;
    vec2 q = p + 1.15 * (vec2(valueNoise(p * 0.75 + vec2(time * 0.016, 3.1)), valueNoise(p * 0.75 + vec2(17.3, -time * 0.013))) - 0.5);
    float n = valueNoise(q * vec2(0.80, 1.85) + vec2(time * 0.006, 40.0));
    if (abs(n - 0.5) > 0.27) return 0.0;                                 // too far away for the small ripples to reach it
    q += 0.22 * (vec2(valueNoise(p * 2.9 + vec2(time * 0.055, 9.0)), valueNoise(p * 2.9 + vec2(31.0, time * 0.047))) - 0.5);
    n = valueNoise(q * vec2(0.80, 1.85) + vec2(time * 0.006, 40.0));
    float line = 1.0 - saturate(abs(n - 0.5) * 7.0);                     // the winding line on which the curtain stands
    if (line <= 0.05) return 0.0;
    rays = valueNoise(q * vec2(15.0, 9.0) + vec2(time * 0.10, 0.0)) * 0.65 + valueNoise(q * vec2(37.0, 21.0) - vec2(time * 0.16, 0.0)) * 0.35;
    return line * line * line * parts;
}

vec3 auroraLight(vec3 dir, vec3 sunDir, float time, float dither, int steps) {
    float amount = auroraAmount(sunDir);
    if (amount <= 0.001 || dir.y < 0.0) return vec3(0.0);
    vec3 sum = vec3(0.0);
    float hue = valueNoise(dir.xz * 1.3 + time * 0.008);                 // some parts lean to blue, others to rose
    for (int i = 0; i < steps; i++) {
        float h = (float(i) + dither) / float(steps);                    // 0 at the lower edge, 1 at the top
        vec2 p = dir.xz * (0.95 + 0.80 * h * sqrt(h)) / (dir.y * 1.7 + 0.30) * 1.5;
        float rays, c = auroraCurtain(p, time, rays);
        if (c <= 0.002) continue;
        float tall = exp(-h * mix(7.0, 2.1, smoothstep(0.25, 0.75, rays)));      // bright pillars reach higher
        float body = smoothstep(0.0, 0.07, h) * tall * (0.35 + 1.25 * rays * rays);
        vec3 col = mix(vec3(0.06, 1.00, 0.36), vec3(0.04, 0.72, 0.78), smoothstep(0.10, 0.36, h));
        col = mix(col, vec3(0.34, 0.20, 1.00), smoothstep(0.28, 0.60, h));
        col = mix(col, mix(vec3(0.40, 0.16, 1.00), vec3(0.95, 0.18, 0.72), smoothstep(0.35, 0.60, hue)), smoothstep(0.50, 0.85, h));
        col += vec3(0.80, 0.06, 0.34) * smoothstep(0.09, 0.0, h) * 0.9;          // a rosy hem
        sum += col * c * body * (1.0 + 1.5 * h);
    }
    float shown = smoothstep(0.0, 0.13, dir.y);
    return sum / float(steps) * 8.5 * shown * amount * AURORA;
}
#endif
