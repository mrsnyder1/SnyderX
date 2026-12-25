// SnyderX - the painted sky: gradient, sun, moon, stars, the Milky Way, nebulae, and the baked panorama (sky with clouds)
// that water and shiny blocks reflect.
#ifndef SKY_GLSL
#define SKY_GLSL

#include "/lib/common.glsl"
#include "/lib/mood.glsl"
#include "/lib/shadowconst.glsl"

float hg(float mu, float g) { float g2 = g * g; return (1.0 - g2) / (4.0 * PI * pow(1.0 + g2 - 2.0 * g * mu, 1.5)); }
float phaseMie(float mu) { return mix(hg(mu, 0.15), hg(mu, 0.76), 0.5); }

// Main light direction for glow and clouds: the sun, handing over to the moon after dusk.
vec3 keyDirection(vec3 sunDir) { return sunDir.y > -0.12 ? sunDir : -sunDir; }

vec3 skyGradient(vec3 dir, vec3 sunDir) {
    vec4 w = moodWeights();
    float h = max(dir.y, 0.0);
    vec3 zen = mood(M_ZENITH), mid = mood(M_MID), hor = mood(M_HORIZON), glow = mood(M_GLOW);
    vec3 key = keyDirection(sunDir);
    float mu = dot(dir, key);
    float side = 0.5 + 0.5 * dot(normalize(dir.xz + 1e-5), normalize(key.xz + 1e-5));   // 1 towards the sun's side
    side = saturate(mix(0.5, side, smoothstep(0.98, 0.6, abs(key.y))));
    // Away from a low sun the horizon turns from coral to teal and rose.
    vec3 horAway = mix(hor, mix(mid * 1.5, hor, 0.38), w.y * (1.0 - w.x));
    vec3 horizon = mix(horAway, hor, smoothstep(0.15, 0.95, side));
    vec3 c = mix(horizon, mid, 1.0 - exp(-h * mix(10.0, 6.0, side)));
    c = mix(c, zen, smoothstep(0.05, 0.80, h) * 0.95);
    // The glow around the light, stretched along the horizon when it is low.
    float low = 1.0 - smoothstep(0.0, 0.5, abs(key.y));
    float halo = pow(saturate(mu), 5.0) * 0.22 + pow(saturate(mu), 40.0) * 0.40 + pow(saturate(mu), 400.0) * 0.6;
    c += glow * halo * mix(0.55, 1.0, w.y) * mix(1.0, NIGHT_SKY >= 1 ? 0.09 : 0.75, w.x);
    c += glow * low * exp(-h * 9.0) * pow(side, 5.0) * 0.55 * (1.0 - w.x) * w.y;
    c *= mix(1.0, 0.75, smoothstep(0.0, -0.35, dir.y));
#if NIGHT_SKY == 2
    // Black above, royal blue below, and a rose and golden glow where the moon stands near the horizon.
    float g = w.x * (1.0 - w.w);
    c *= mix(vec3(1.0), mix(vec3(1.10, 0.95, 0.95), vec3(0.95, 0.60, 0.34), smoothstep(0.05, 0.75, h)), g);
    c += vec3(0.060, 0.016, 0.075) * exp(-h * 11.0) * (0.35 + side) * g;
    c += vec3(0.95, 0.17, 0.20) * low * pow(side, 7.0) * exp(-h * 8.0) * 0.30 * g;
    c += (vec3(1.0, 0.30, 0.26) * pow(saturate(mu), 45.0) * 0.16 + vec3(1.0, 0.50, 0.16) * pow(saturate(mu), 420.0) * 0.55) * g;
#elif NIGHT_SKY == 1
    // The galaxy stands before a darker sky: almost black above, deep teal blue at the horizon.
    float g = w.x * (1.0 - w.w);
    c *= mix(vec3(1.0), mix(vec3(0.85, 1.05, 0.80), vec3(0.62, 0.36, 0.30), smoothstep(0.02, 0.50, h)), g);
    c += vec3(1.0, 0.52, 0.14) * (pow(saturate(mu), 60.0) * 0.10 + pow(saturate(mu), 500.0) * 0.35) * g;
#endif
    return c;
}

vec3 sunDisc(vec3 dir, vec3 sunDir) {
    float d = acos(clamp(dot(dir, sunDir), -1.0, 1.0));
    float r = 0.021;
    return sunlight() * 2.6 * smoothstep(r, r * 0.80, d) * smoothstep(-0.06, 0.0, sunDir.y);
}

// Directions in the frame that turns with the stars.
vec3 celestial(vec3 dir, vec3 sunDir) {
    float r = radians(sunPathRotation);
    vec3 axis = vec3(0.0, sin(r), cos(r));
    return vec3(dot(dir, sunDir), dot(dir, cross(axis, sunDir)), dot(dir, axis));
}

vec3 moonDisc(vec3 dir, vec3 sunDir, out float mask) {
    vec3 m = -sunDir;
    float r = 0.030 * MOON_SIZE;
    float d = acos(clamp(dot(dir, m), -1.0, 1.0));
    mask = smoothstep(r, r * 0.93, d);
    if (mask <= 0.0) return vec3(0.0);
    vec3 t = normalize(cross(m, vec3(0.0, 0.31, 0.95))), b = cross(m, t);
    vec2 uv = vec2(dot(dir, t), dot(dir, b)) / r;
    float maria = fbm(uv * 1.9 + 7.3, 4);
    float limb = sqrt(max(1.0 - dot(uv, uv), 0.0));
    vec3 c = mix(vec3(0.62, 0.80, 1.05), vec3(1.0, 1.02, 1.05), smoothstep(0.38, 0.62, maria));
#if NIGHT_SKY >= 1
    c *= mix(vec3(1.05, 0.66, 0.26), vec3(1.10, 0.52, 0.12), smoothstep(0.55, 0.05, m.y));      // golden, deeper when it is low
#endif
    return c * (0.75 + 0.35 * limb) * (NIGHT_SKY >= 1 ? 1.15 : 2.1) * mask;
}

vec3 starLayer(vec3 p, float n, float chance, float size, float time) {
    vec3 q = p * n, cell = floor(q);
    float h = hash13(cell + 17.0);
    if (h > chance) return vec3(0.0);
    vec3 o = vec3(hash13(cell + 3.1), hash13(cell + 5.7), hash13(cell + 9.2)) * 0.6 + 0.2;
    vec3 s = normalize(cell + o) * n;          // put the star on the sphere, not beside it
    float d = length(q - s);
    float m = h / chance;                      // 0..1: brightness and colour
    float b = exp(-d * d / (size * size)) * (0.18 + pow(m, 9.0) * 3.2);
    b *= 0.75 + 0.25 * sin(time * (1.0 + 3.0 * o.x) + o.y * 40.0);
    vec3 tint = mix(vec3(0.50, 0.70, 1.25), vec3(1.15, 1.0, 0.85), smoothstep(0.35, 0.95, o.z));
    return tint * b;
}

#include "/lib/aurora.glsl"
#include "/lib/galaxy.glsl"
#include "/lib/spirals.glsl"
vec3 nightSky(vec3 dir, vec3 sunDir, float time) {
    float vis = moodWeights().x * (1.0 - moodWeights().w);
    if (vis <= 0.001 || dir.y < -0.05) return vec3(0.0);
    vec3 c = celestial(dir, sunDir);
    vec3 col = vec3(0.0);
#if NIGHT_SKY == 2
    col = spiralSky(c, time) * MILKY_WAY;
    vec3 sp = starLayer(c, 85.0, 0.090, 0.080, time) * 1.5;
    sp += starLayer(c, 140.0, 0.150, 0.115, time) * 1.15;
    sp += starLayer(c, 230.0, 0.150, 0.170, time) * 0.7;
    sp += gemStars(c, 15.0, 0.16, time) + gemStars(c, 31.0, 0.06, time) * 0.6 + fallingStar(dir, time);
    col += sp * STARS;
    return col * vis * smoothstep(-0.02, 0.10, dir.y) * NIGHT_BRIGHTNESS;
#elif NIGHT_SKY == 1
    float dense;
    col = galaxy2(c, dense) * MILKY_WAY;
    dense *= MILKY_WAY;
    vec3 st = starLayer(c, 42.0, 0.030, 0.070, time) * vec3(0.55, 0.85, 1.6) * 2.4;      // a few large blue ones
    st += starLayer(c, 85.0, 0.110, 0.080, time) * 1.7;
    st += starLayer(c, 140.0, 0.170 + 0.10 * dense, 0.115, time) * 1.35;
    st += starLayer(c, 230.0, 0.160 + 0.25 * dense, 0.170, time) * 0.85;
    col += st * STARS + northernLights(dir, time) * (1.0 - auroraAmount(sunDir));
    return col * vis * smoothstep(-0.02, 0.10, dir.y) * NIGHT_BRIGHTNESS;
#endif
    // Milky Way: a tilted band with dark dust lanes and coloured clouds of gas.
    vec3 mwN = normalize(vec3(0.42, 0.66, -0.62));
    float b = dot(c, mwN);
    float warp = valueNoise3(c * 3.0) - 0.5;
    float band = exp(-sq((b + warp * 0.16) / 0.21));
    float n1 = valueNoise3(c * 6.0) * 0.55 + valueNoise3(c * 13.0) * 0.28 + valueNoise3(c * 29.0) * 0.17;
    float dust = smoothstep(0.42, 0.66, valueNoise3(c * 5.0 + 31.0) * 0.55 + valueNoise3(c * 11.0 + 9.0) * 0.30 + valueNoise3(c * 24.0) * 0.15);
    dust *= exp(-sq((b + warp * 0.10) / 0.085));
    float mw = band * smoothstep(0.25, 0.80, n1) * (1.0 - 0.85 * dust);
    vec3 gas = mix(vec3(0.05, 0.13, 0.46), vec3(0.30, 0.13, 0.50), smoothstep(0.35, 0.7, valueNoise3(c * 2.3 + 4.0)));
    gas = mix(gas, vec3(0.06, 0.36, 0.42), smoothstep(0.55, 0.8, valueNoise3(c * 2.9 + 14.0)) * 0.7);
    col += gas * mw * 0.60 * MILKY_WAY;
    col += vec3(0.45, 0.42, 0.60) * pow(mw, 3.0) * 0.5 * MILKY_WAY;
    // Stars: a few large, many tiny; they crowd together in the band.
    float crowd = band * (1.0 - 0.7 * dust) * MILKY_WAY;
    vec3 s = starLayer(c, 60.0, 0.050, 0.075, time) * 1.6;
    s += starLayer(c, 115.0, 0.070 + 0.10 * crowd, 0.11, time);
    s += starLayer(c, 210.0, 0.050 + 0.24 * crowd, 0.17, time) * 0.65;
    col += s * STARS;
    return col * vis * smoothstep(-0.02, 0.16, dir.y) * NIGHT_BRIGHTNESS;
}

#include "/lib/endsky.glsl"
// The End: streams of stars, or the violet nebula.
vec3 endSky(vec3 dir, float time) {
#if END_SKY == 1
    return endStreams(dir, time);
#endif
    vec3 q = dir + 0.35 * (vec3(valueNoise3(dir * 2.1), valueNoise3(dir * 2.1 + 9.0), valueNoise3(dir * 2.1 + 21.0)) - 0.5);
    float n = valueNoise3(q * 2.5 + 5.0) * 0.48 + valueNoise3(q * 6.0) * 0.27 + valueNoise3(q * 14.0) * 0.15 + valueNoise3(q * 31.0) * 0.10;
    vec3 c = mix(vec3(0.006, 0.004, 0.030), vec3(0.085, 0.022, 0.190), smoothstep(0.42, 0.78, n));
    c = mix(c, vec3(0.012, 0.090, 0.170), smoothstep(0.52, 0.85, valueNoise3(q * 3.1 + 20.0) * 0.7 + n * 0.3) * 0.7);
    c += vec3(0.30, 0.14, 0.40) * pow(smoothstep(0.60, 0.85, n), 2.0) * 0.6;
    return c + (starLayer(dir, 60.0, 0.06, 0.075, time) * 1.6 + starLayer(dir, 130.0, 0.15, 0.12, time)) * STARS;
}

#ifndef NO_PANORAMA
// Panorama of the sky with clouds, upper hemisphere; filled a few rows per frame by prepare1.csh.
uniform sampler2D pano_sampler;
const vec2 PANO = vec2(768.0, 256.0);
vec2 panoUv(vec3 dir) { return vec2(atan(dir.z, dir.x) / TAU + 0.5, sqrt(saturate(asin(clamp(dir.y, 0.0, 1.0)) / (0.5 * PI)))); }
vec3 skyPanorama(vec3 dir) {
    vec2 uv = panoUv(normalize(vec3(dir.x, max(dir.y, 0.002), dir.z)));
    vec2 p = uv * PANO - 0.5, f = fract(p); ivec2 i = ivec2(floor(p));
    vec3 s[4];
    for (int k = 0; k < 4; k++) {
        ivec2 q = i + ivec2(k & 1, k >> 1);
        q.x = (q.x + int(PANO.x)) % int(PANO.x); q.y = clamp(q.y, 0, int(PANO.y) - 1);
        s[k] = texelFetch(pano_sampler, q, 0).rgb;
    }
    return mix(mix(s[0], s[1], f.x), mix(s[2], s[3], f.x), f.y);
}
#endif

#endif
