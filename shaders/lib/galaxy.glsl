// SnyderX - the blazing galaxy: a night sky with a torn, glowing Milky Way, nebulae around bright stars, and northern lights.
#ifndef GALAXY_GLSL
#define GALAXY_GLSL

float gFbm(vec3 p) { return valueNoise3(p) * 0.50 + valueNoise3(p * 2.13 + 7.1) * 0.27 + valueNoise3(p * 4.41 + 3.3) * 0.15 + valueNoise3(p * 9.07 + 1.7) * 0.08; }
// Thin branching veins: 1 on the vein, 0 beside it.
float gVein(vec3 p) { return 1.0 - abs(2.0 * valueNoise3(p) - 1.0); }

// A cloud of gas lit by the star inside it.
vec3 nebula(vec3 c, vec3 at, float size, vec3 tint, vec3 star, float n) {
    float d = length(c - at) / size;
    if (d > 2.6) return vec3(0.0);
    d *= 0.45 + 1.35 * n;
    return tint * exp(-d * d * 2.4) * smoothstep(0.15, 0.75, n) * 1.2 + star * (exp(-d * d * 160.0) * 2.6 + exp(-d * 9.0) * 0.45);
}

// Colour of the galaxy in the frame that turns with the stars. crowd: how closely the stars stand.
vec3 galaxy2(vec3 c, out float crowd) {
    vec3 n0 = normalize(vec3(0.42, 0.66, -0.62));
    float b = dot(c, n0);
    crowd = 0.0;
    vec3 col = vec3(0.0);
    if (abs(b) < 0.75) {
        vec3 q = c + 0.10 * (vec3(valueNoise3(c * 4.0), valueNoise3(c * 4.0 + 19.0), valueNoise3(c * 4.0 + 37.0)) - 0.5);
        float x = dot(q, n0) + (valueNoise3(c * 2.2 + 5.0) - 0.5) * 0.10;
        float haze = exp(-sq(x / 0.27)), body = exp(-sq(x / 0.150));
        crowd = haze;
        col = vec3(0.030, 0.050, 0.110) * haze * haze + vec3(0.20, 0.22, 0.32) * pow(haze, 5.0) * 0.50;
        if (body > 0.01) {
            float big = gFbm(q * 5.5 + 11.0), fine = gFbm(q * 17.0 + 2.0);
            float light = smoothstep(0.36, 0.66, big * 0.55 + fine * 0.45);
            // Amber on one side, crimson and magenta where hydrogen glows, white and rose light breaking through in the middle.
            float side = x + (big - 0.5) * 0.30;
            vec3 gas = mix(vec3(0.60, 0.27, 0.17), vec3(0.74, 0.50, 0.46), smoothstep(0.46, 0.62, fine));
            float amber = smoothstep(-0.05, 0.05, side) * smoothstep(0.34, 0.50, valueNoise3(q * 7.5 + 50.0) * 0.55 + fine * 0.45);
            gas = mix(gas, mix(vec3(0.42, 0.095, 0.010), vec3(0.95, 0.330, 0.040), light), amber);
            float red = smoothstep(0.47, 0.60, valueNoise3(q * 6.0 + 71.0) * 0.65 + fine * 0.35) * smoothstep(0.02, 0.35, body);
            gas = mix(gas, mix(vec3(0.78, 0.014, 0.012), vec3(0.80, 0.022, 0.110), smoothstep(0.46, 0.66, valueNoise3(q * 4.4 + 90.0))), red);
            float violet = smoothstep(0.64, 0.78, valueNoise3(q * 11.0 + 33.0));
            gas = mix(gas, vec3(0.30, 0.16, 0.90), violet * 0.40);
            col = col * (1.0 - body * 0.6) + gas * body * (0.10 + 0.95 * light);
            float hot = smoothstep(0.52, 0.72, valueNoise3(q * 8.0 + 15.0) * 0.6 + fine * 0.4) * smoothstep(0.35, 0.9, body);
            col += vec3(1.0, 0.72, 0.60) * hot * light * 0.85;
            // Dust: smoke torn into ragged black shreds, thickest along the middle.
            vec3 w = q + 0.045 * (vec3(gFbm(q * 13.0), gFbm(q * 13.0 + 9.0), gFbm(q * 13.0 + 21.0)) - 0.5);
            float ragged = gFbm(w * 15.0 + 60.0) * 0.52 + valueNoise3(w * 64.0) * 0.18 + valueNoise3(w * 128.0 + 5.0) * 0.16 + valueNoise3(q * 4.2 + 23.0) * 0.14;
            float smoke = smoothstep(0.480, 0.575, ragged);
            float shreds = smoothstep(0.62, 0.95, gVein(w * 30.0) * 0.55 + gVein(w * 66.0 + 4.0) * 0.45) * smoothstep(0.40, 0.49, ragged);
            float dust = saturate(smoke * 0.92 + shreds * 0.7) * smoothstep(0.04, 0.35, body);
            col *= mix(vec3(1.0), vec3(0.085, 0.030, 0.034), dust);
            crowd *= 1.0 - 0.8 * dust;
        }
    }
    float nn = valueNoise3(c * 9.0 + 3.0) * 0.6 + valueNoise3(c * 21.0) * 0.4;
    const vec3 PINK = vec3(0.62, 0.020, 0.200), BLUE = vec3(0.020, 0.130, 0.520), W = vec3(1.0, 0.86, 0.66), B = vec3(0.45, 0.70, 1.30);
    col += nebula(c, normalize(vec3(-0.80, 0.52, 0.32)), 0.105, PINK, W, nn);
    col += nebula(c, normalize(vec3(-0.76, 0.60, 0.27)), 0.060, vec3(0.50, 0.20, 0.03), W, nn);
    col += nebula(c, normalize(vec3(-0.84, 0.40, 0.46)), 0.070, BLUE, B, nn);
    col += nebula(c, normalize(vec3(-0.68, 0.45, 0.60)), 0.060, PINK, B, nn);
    col += nebula(c, normalize(vec3(-0.70, -0.66, -0.20)), 0.110, PINK, B, nn);
    col += nebula(c, normalize(vec3(-0.60, -0.76, -0.08)), 0.070, BLUE, B, nn);
    col += nebula(c, normalize(vec3(-0.55, -0.35, 0.75)), 0.090, BLUE, B, nn);
    col += nebula(c, normalize(vec3(0.10, 0.62, 0.78)), 0.100, PINK, W, nn);
    col += nebula(c, normalize(vec3(-0.05, -0.90, 0.42)), 0.100, PINK, W, nn);
    return col;
}

// Northern lights: soft green curtains low in the sky, drifting slowly.
vec3 northernLights(vec3 dir, float time) {
    if (dir.y < 0.0 || dir.y > 0.75) return vec3(0.0);
    vec2 f = normalize(dir.xz + 1e-5);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 2; i++) {
        float k = float(i);
        vec2 p = f * (1.3 + 0.5 * k) + vec2(time * 0.012, -time * 0.007) + k * 13.0;
        float foot = 0.07 + 0.13 * k + 0.26 * valueNoise(p);
        float h = dir.y - foot;
        float rays = 0.55 + 0.45 * valueNoise(vec2(dot(f, vec2(37.0, 11.0)) + valueNoise(p * 3.0) * 6.0 + time * 0.10, dir.y * 2.0 + k * 5.0));
        float curtain = smoothstep(-0.030, 0.012, h) * exp(-max(h, 0.0) * 8.5) * rays;
        float here = smoothstep(0.46, 0.72, valueNoise(f * 1.15 + vec2(-time * 0.009, time * 0.011) + 40.0 + k * 9.0));
        sum += mix(vec3(0.010, 0.52, 0.30), vec3(0.030, 0.26, 0.42), smoothstep(0.04, 0.26, h)) * curtain * here;
    }
    return sum * 0.85 * AURORA;
}
#endif
