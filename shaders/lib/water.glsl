// SnyderX - the water surface: waves, the surf that rolls towards the shore, and glitter.
#ifndef WATER_GLSL
#define WATER_GLSL
#include "/lib/common.glsl"

float waveHeight(vec2 p, float time) {
    float h = 0.0, a = 0.050, f = 0.28;
    vec2 dir = vec2(0.8, 0.6);
    p += vec2(valueNoise(p * 0.13 + time * 0.05), valueNoise(p * 0.13 + 40.0)) * 3.0;
    for (int i = 0; i < 6; i++) {
        float ph = dot(p, dir) * f + time * (0.9 + 0.30 * float(i));
        h += a * (1.0 - abs(sin(ph)));
        dir = mat2(0.62, 0.785, -0.785, 0.62) * dir;
        f *= 1.72; a *= 0.56;
    }
    h += (valueNoise(p * 1.9 + time * 0.6) - 0.5) * 0.026;
    return h * WATER_WAVES;
}
vec3 waveNormal(vec2 p, float time) {
    const float e = 0.05;
    float h = waveHeight(p, time);
    return normalize(vec3(h - waveHeight(p + vec2(e, 0.0), time), e, h - waveHeight(p + vec2(0.0, e), time)));
}

// Distances to the nearest and second nearest point of a jittered grid: their difference draws the lace of sea foam.
float lace(vec2 p) {
    vec2 i = floor(p), f = p - i;
    float d1 = 9.0, d2 = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        vec2 o = vec2(x, y);
        float d = length(o + hash22(i + o) - f);
        if (d < d1) { d2 = d1; d1 = d; } else d2 = min(d2, d);
    }
    return 1.0 - smoothstep(0.0, 0.30, d2 - d1);
}

// Surf. d = distance to the shore in blocks. x = foam (0..1), y = the bright leading edge of each wave.
vec2 surf(vec2 p, float d, float time) {
    if (d > 9.5 || SURF_FOAM <= 0.0) return vec2(0.0);
    float warp = (fbm(p * 0.22 + time * 0.03, 3) - 0.45) * 3.4 + (valueNoise(p * 1.1 - time * 0.15) - 0.5) * 0.7;
    float x = d + warp;
    float ph = x / 4.2 + time * 0.13;                  // constant along a wave; waves run towards d = 0
    float id = floor(ph), u = ph - id;                 // u = 0 at the leading edge, 1 far behind it
    float power = 0.45 + 0.55 * hash12(vec2(id, 3.0));
    power *= smoothstep(9.3, 4.5, d) * (0.55 + 0.6 * valueNoise(p * 0.10 + id * 7.0));
    float edge = smoothstep(0.0, 0.02, u) * smoothstep(0.13, 0.035, u);
    vec2 lp = p * 1.25 + vec2(warp * 0.4, time * 0.08);
    float net = max(lace(lp), lace(lp * 2.3 + 5.0) * 0.75);
    float body = smoothstep(0.02, 0.06, u) * exp(-u * 2.4);
    float foam = body * (0.30 + 0.95 * net * net);
    // A thin line where the water touches the land, always there.
    float lick = smoothstep(1.05, 0.50, d + (valueNoise(p * 2.3 + time * 0.5) - 0.5) * 0.7);
    foam = max(foam * power, lick * 0.45 * (0.4 + 0.6 * net));
    return vec2(foam, edge * power + lick * 0.25);
}

// Sparkles on the water: facets that catch the light for a moment. Pastel hues, like mother of pearl.
vec3 glitter(vec2 p, float dist, float time) {
    float lod = max(log2(dist / 10.0), 0.0), l0 = floor(lod), f = lod - l0;
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 2; k++) {
        float size = 0.16 * exp2(l0 + float(k));
        vec2 q = p / size; q.x += sin(q.y * 0.7 + time) * 0.3;
        vec2 c = floor(q), r = hash22(c + 7.0 * (l0 + float(k)));
        float tw = pow(saturate(sin(time * (1.2 + 2.4 * r.x) + r.y * TAU * 3.0)), 14.0);
        tw *= step(0.35 + 0.3 * saturate(dist / 200.0), hash12(c + 3.0));
        float d = length(q - c - 0.3 - r.yx * 0.4);
        vec3 hue = 0.62 + 0.38 * cos(TAU * (r.x * 1.7 + r.y + vec3(0.0, 0.33, 0.60)));
        sum += hue * tw * smoothstep(mix(0.28, 0.16, saturate(dist / 150.0)), 0.03, d) * (k == 0 ? 1.0 - f : f);
    }
    return sum;
}
// Midday sun on the sea: white stars that flash on the swells, out to the horizon. pp: position seen from the eye.
// Seen at a slant the surface is squeezed, so each star is stretched along the view to look upright and round.
vec3 sunSparks(vec2 p, vec3 pp, float time) {
    float dist = length(pp), slant = clamp(abs(pp.y) / dist, 0.02, 1.0);
    vec2 away = normalize(pp.xz + 1e-4), side = vec2(-away.y, away.x);
    float r0 = max(dist, 3.0) * 0.0026;                                       // size of a star: the same on screen at any distance
    float lod = log2(max(r0 * 5.0 / slant, 0.25)), l0 = floor(lod), f = lod - l0, sum = 0.0;
    for (int k = 0; k < 2; k++) {
        float size = exp2(l0 + float(k));
        vec2 q = p / size, c = floor(q), u = q - c;
        vec2 b = abs(u - 0.5);
        float fade = smoothstep(0.5, 0.36, max(b.x, b.y)) * (k == 0 ? 1.0 - f : f);
        int many = int(clamp(0.6 / slant, 1.0, 6.0));                         // flat cells far away hold several
        for (int i = 0; i < many; i++) {
            vec2 r = hash22(c + 13.0 * (l0 + float(k)) + float(i) * 57.0), o = hash22(c.yx + float(i) * 31.0 + 5.0 + l0 + float(k));
            vec2 at = 0.15 + 0.7 * o;
            float swell = valueNoise((c + at) * size * 0.06 + time * 0.06) * 0.6 + valueNoise((c + at) * size * 0.23 - time * 0.11) * 0.4;
            if (r.x > 0.10 + 0.80 * smoothstep(0.44, 0.70, swell)) continue;
            float tw = pow(saturate(sin(time * (0.8 + 1.7 * r.y) + r.x * TAU * 7.0)), 8.0);
            vec2 d = (u - at) * size;
            d = abs(vec2(dot(d, side), dot(d, away) * slant)) / (r0 * (0.45 + 0.9 * r.y * r.y));
            sum += (exp(-dot(d, d) * 2.2) * 1.5 + smoothstep(0.55, 0.9, r.y) * (exp(-d.x * 0.75 - d.y * 5.0) + exp(-d.y * 0.75 - d.x * 5.0)) * 0.8) * tw * fade;
        }
    }
    return vec3(1.0, 0.99, 0.95) * sum;
}
#endif
