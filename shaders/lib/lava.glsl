// SnyderX - lava: a dark crust, torn by a net of glowing cracks that drifts and breathes. Drawn in the game's own pixels.
#ifndef LAVA_GLSL
#define LAVA_GLSL

// 0 cold crust .. 1 white hot.
vec3 lavaRamp(float v) {
    vec3 c = mix(vec3(0.030, 0.0006, 0.0008), vec3(0.15, 0.008, 0.002), smoothstep(0.06, 0.36, v));
    c = mix(c, vec3(0.80, 0.105, 0.006), smoothstep(0.30, 0.56, v));
    c = mix(c, vec3(1.10, 0.440, 0.045), smoothstep(0.54, 0.78, v));
    return mix(c, vec3(1.30, 0.900, 0.400), smoothstep(0.78, 1.0, v));
}
// Distance to the nearest crack between plates of crust.
float crackDistance(vec2 p, float time) {
    vec2 i = floor(p), f = p - i;
    float d1 = 9.0, d2 = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        vec2 o = vec2(x, y), h = hash22(i + o);
        float d = length(o + 0.5 + 0.40 * sin(time * (0.25 + 0.3 * h.x) + h * TAU) - f);
        if (d < d1) { d2 = d1; d1 = d; } else d2 = min(d2, d);
    }
    return d2 - d1;
}
// shore: distance to solid ground in blocks (10 = far).
vec3 lavaSurface(vec3 wp, vec3 N, float dist, float shore, float time) {
    float texel = 16.0 / exp2(floor(max(log2(max(dist, 1.0) / 18.0), 0.0)));       // coarser far away, or it would flicker
    if (abs(N.y) < 0.5) {
        // Falling lava: long bright threads running down.
        vec2 p = vec2(abs(N.x) > 0.5 ? wp.z : wp.x, wp.y);
        p = (floor(p * texel) + 0.5) / texel;
        float a = valueNoise(vec2(p.x * 5.0, p.y * 0.55 + time * 0.55)), b = valueNoise(vec2(p.x * 11.0 + 7.0, p.y * 1.3 + time * 0.95));
        return lavaRamp(0.30 + 0.62 * smoothstep(0.30, 0.80, a * 0.6 + b * 0.4)) * LAVA_GLOW;
    }
    vec2 p = (floor(wp.xz * texel) + 0.5) / texel;
    p += vec2(time * 0.045, time * 0.020);
    vec2 warp = vec2(valueNoise(p * 0.45 + time * 0.03), valueNoise(p * 0.45 + 31.0 - time * 0.025)) - 0.5;
    vec2 q = p + warp * 1.7;
    float wide = crackDistance(q * vec2(0.34, 0.46), time), fine = crackDistance(q * vec2(1.05, 1.35) + 9.0, time * 1.3);
    float heat = valueNoise(p * 0.13 + time * 0.020) * 0.65 + valueNoise(p * 0.37 - time * 0.03) * 0.35;      // some places are hotter
    heat = smoothstep(0.36, 0.80, heat);
    float v = 0.00 + 0.13 * valueNoise(p * 2.3) + 0.09 * heat;
    v += (1.0 - smoothstep(0.0, 0.14 + 0.13 * heat, wide)) * (0.62 + 0.30 * heat);
    v += (1.0 - smoothstep(0.0, 0.16, fine)) * (0.06 + 0.30 * heat);
    v += (hash12(floor(wp.xz * texel) + 3.0) - 0.5) * 0.10;                                                    // grain
    v += smoothstep(1.6, 0.0, shore) * 0.30;                                                                   // it stays hot where it laps at the rock
    v = min(v, 1.0);
    // Far away the net melts into a calm golden red.
    v = mix(v, 0.36 + 0.22 * heat, smoothstep(50.0, 190.0, dist) * 0.75);
    return lavaRamp(v) * LAVA_GLOW;
}
#endif
