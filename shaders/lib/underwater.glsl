// SnyderX - the world below the surface: how water swallows light, what colour it glows, and the net of light on the sand.
#ifndef UNDERWATER_GLSL
#define UNDERWATER_GLSL
#include "/lib/sky.glsl"

const float SEA_LEVEL = 62.9;

vec3 waterTransmittance(float d) { return exp(-vec3(0.150, 0.042, 0.030) * d); }

// Water evens out the colour of the light: without this an orange evening sun would turn the sea acid green.
vec3 underwaterLight(vec3 c) { return mix(vec3(dot(c, vec3(0.25, 0.45, 0.30))) * vec3(0.92, 1.0, 1.06), c, 0.25); }

// How dark it is down here: 1 at night, or where hardly any sky reaches.
float seaDark(float open) { return max(moodWeights().x, 1.0 - smoothstep(0.02, 0.35, open)); }

// The colour of endless water in a direction: bright turquoise towards the surface and the sun, deep blue below.
// open = how much sky reaches this place (0 in a flooded cave).
vec3 waterGlow(vec3 dir, vec3 sunDir, float camY, float open) {
    vec3 key = keyDirection(sunDir);
    vec3 shallow = mood(M_WATER_SHALLOW), deep = mood(M_WATER_DEEP);
    float up = smoothstep(-0.75, 0.95, dir.y);
    vec3 c = mix(deep * 0.75, mix(deep, shallow, 0.62), up * up);
    vec3 bent = normalize(vec3(key.x, max(key.y, 0.0) * 1.33 + 0.55, key.z));        // light arrives steeply under water
    float mu = saturate(dot(dir, bent));
    c += (underwaterLight(sunlight()) * vec3(0.020, 0.095, 0.095) + moonlight() * vec3(0.03, 0.12, 0.16)) * (pow(mu, 4.0) * 0.55 + pow(mu, 24.0) * 0.8);
    float depth = max(SEA_LEVEL - camY, 0.0);
    c *= mix(0.10, 1.0, open) * exp(-depth * 0.018);
#if NIGHT_SEA == 1
    // The night sea: almost black below, blue-green above, and a far blue shine where the water has no end.
    vec3 n = mix(vec3(0.0004, 0.0026, 0.0036), vec3(0.0004, 0.0085, 0.0105), smoothstep(-0.7, 0.8, dir.y));
    n += vec3(0.0003, 0.0110, 0.0270) * exp(-abs(dir.y + 0.03) * 8.0) * (0.35 + 0.65 * smoothstep(0.35, 0.75, valueNoise(vec2(atan(dir.z, dir.x) * 1.6, dir.y * 3.0) + 5.0)));
    c = mix(c, n, seaDark(open));
#endif
    return c;
}

// The bright net that waves throw on everything below. Follows the light down from the surface.
float caustics(vec3 wp, vec3 lightDir, float time) {
    vec2 p = wp.xz + lightDir.xz / max(lightDir.y, 0.35) * (SEA_LEVEL - wp.y);
    p *= 0.42;
    p += vec2(sin(p.y * 1.3 + time * 0.7), cos(p.x * 1.1 - time * 0.6)) * 0.28;
    float sum = 0.0;
    for (int k = 0; k < 2; k++) {
        vec2 q = k == 0 ? p : mat2(0.8, 0.6, -0.6, 0.8) * p * 1.37 + 7.0;
        vec2 i = floor(q), f = q - i;
        float d1 = 9.0, d2 = 9.0;
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
            vec2 o = vec2(x, y), h = hash22(i + o);
            float d = length(o + 0.5 + 0.42 * sin(time * (0.7 + 0.5 * h.x) + h * TAU) - f);
            if (d < d1) { d2 = d1; d1 = d; } else d2 = min(d2, d);
        }
        sum += pow(1.0 - smoothstep(0.0, 0.42, d2 - d1), 2.2);
    }
    return sum;
}
float causticsFast(vec3 wp, vec3 lightDir, float time) {
    vec2 p = (wp.xz + lightDir.xz / max(lightDir.y, 0.35) * (SEA_LEVEL - wp.y)) * 0.42;
    p += vec2(sin(p.y * 1.3 + time * 0.7), cos(p.x * 1.1 - time * 0.6)) * 0.28;
    vec2 i = floor(p), f = p - i;
    float d1 = 9.0, d2 = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        vec2 o = vec2(x, y), h = hash22(i + o);
        float d = length(o + 0.5 + 0.42 * sin(time * (0.7 + 0.5 * h.x) + h * TAU) - f);
        if (d < d1) { d2 = d1; d1 = d; } else d2 = min(d2, d);
    }
    return pow(1.0 - smoothstep(0.0, 0.42, d2 - d1), 2.2) * 2.0;
}
#endif
