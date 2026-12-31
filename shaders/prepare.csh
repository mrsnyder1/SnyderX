#version 430
// SnyderX - mixes the palette of this moment (see lib/mood.glsl).
layout(local_size_x = 1, local_size_y = 1, local_size_z = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);

#include "/lib/common.glsl"
#include "/lib/endsky.glsl"
#define MOOD_WRITE
#include "/lib/mood.glsl"

layout(rgba16f) uniform image2D mood_img;
#if DAY_SKY == 1
#define FISH_APART             // prepare_a.csh places the fish
#include "/lib/skylife_write.glsl"
uniform vec3 cameraPosition;
#endif
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform float rainStrength;
uniform int moonPhase;
uniform vec3 fogColor;
uniform float frameTimeCounter;

#include "/lib/wood.glsl"
#include "/lib/jungle.glsl"
#include "/lib/aurora.glsl"
// The dark forest: moonlight at any hour, blue mist, a pale teal sky.
const vec3 WOOD_MOOD[16] = vec3[16](
    vec3(0.85, 1.60, 2.10), vec3(0.45, 0.95, 1.50), vec3(0.560, 1.180, 1.600), vec3(0.400, 0.920, 1.340), vec3(0.200, 0.400, 0.520),
    vec3(0.006, 0.045, 0.095), vec3(0.020, 0.115, 0.190), vec3(0.030, 0.190, 0.330), vec3(0.120, 0.320, 0.440),
    vec3(0.280, 0.470, 0.600), vec3(0.070, 0.190, 0.290), vec3(0.012, 0.055, 0.095), vec3(0.160, 0.330, 0.460), vec3(0.0),
    vec3(0.002, 0.030, 0.055), vec3(0.004, 0.120, 0.190));
void put(int i, vec3 c) { imageStore(mood_img, ivec2(i, 0), vec4(max(c, 0.0), 1.0)); }

// Order: the M_ constants. Radiance as it should appear on screen; light colours are irradiance.
const vec3 DAY[16] = vec3[16](
    vec3(3.90, 3.60, 3.05), vec3(0.0), vec3(0.40, 0.72, 1.50), vec3(0.42, 0.62, 1.12), vec3(0.34, 0.56, 0.90),
    vec3(0.022, 0.125, 0.52), vec3(0.085, 0.31, 0.80), vec3(0.47, 0.72, 0.98), vec3(0.95, 0.90, 0.88),
    vec3(1.35, 1.32, 1.36), vec3(0.56, 0.72, 1.06), vec3(0.13, 0.27, 0.64), vec3(1.10, 1.16, 1.32), vec3(0.0),
    vec3(0.004, 0.075, 0.300), vec3(0.008, 0.500, 0.600));
// The height of an anime summer.
const vec3 NOON[16] = vec3[16](
    vec3(4.90, 4.30, 3.05), vec3(0.0), vec3(0.50, 0.88, 1.48), vec3(0.50, 0.76, 1.12), vec3(0.17, 0.50, 0.92),
    vec3(0.001, 0.092, 0.530), vec3(0.002, 0.225, 0.800), vec3(0.150, 0.560, 0.970), vec3(0.22, 0.42, 0.62),
    vec3(1.55, 1.55, 1.52), vec3(0.50, 0.82, 1.14), vec3(0.120, 0.390, 0.850), vec3(1.30, 1.38, 1.46), vec3(0.0),
    vec3(0.002, 0.210, 0.520), vec3(0.008, 0.640, 0.690));
const vec3 GOLD[16] = vec3[16](
    vec3(5.90, 2.45, 0.82), vec3(0.0), vec3(0.09, 0.19, 0.88), vec3(0.21, 0.19, 0.62), vec3(0.30, 0.19, 0.36),
    vec3(0.003, 0.026, 0.265), vec3(0.008, 0.135, 0.46), vec3(0.95, 0.40, 0.33), vec3(1.65, 0.66, 0.16),
    vec3(1.70, 0.92, 0.50), vec3(1.00, 0.33, 0.22), vec3(0.026, 0.085, 0.330), vec3(1.25, 0.66, 0.60), vec3(0.0),
    vec3(0.004, 0.030, 0.170), vec3(0.010, 0.260, 0.340));
const vec3 DUSK[16] = vec3[16](
    vec3(2.60, 0.70, 0.42), vec3(0.0), vec3(0.06, 0.10, 0.62), vec3(0.18, 0.10, 0.44), vec3(0.16, 0.070, 0.24),
    vec3(0.003, 0.009, 0.110), vec3(0.030, 0.034, 0.250), vec3(0.60, 0.16, 0.24), vec3(1.30, 0.36, 0.16),
    vec3(1.20, 0.46, 0.26), vec3(0.34, 0.10, 0.20), vec3(0.008, 0.022, 0.150), vec3(0.34, 0.21, 0.50), vec3(0.0),
    vec3(0.003, 0.014, 0.110), vec3(0.006, 0.110, 0.260));
const vec3 NIGHT[16] = vec3[16](
    vec3(0.0), vec3(0.075, 0.22, 0.92), vec3(0.010, 0.034, 0.27), vec3(0.009, 0.022, 0.19), vec3(0.0045, 0.013, 0.088),
    vec3(0.0010, 0.0030, 0.030), vec3(0.0020, 0.0090, 0.075), vec3(0.0100, 0.0200, 0.115), vec3(0.030, 0.130, 0.520),
    vec3(0.42, 0.82, 1.55), vec3(0.020, 0.105, 0.46), vec3(0.0016, 0.0060, 0.045), vec3(0.055, 0.190, 0.62), vec3(0.0),
    vec3(0.0008, 0.0050, 0.045), vec3(0.0015, 0.030, 0.130));

void main() {
    if (!HAS_SKY) {
        // The Nether keeps its own fog colour, richer; the End gets a violet nebula.
        vec3 f = srgbToLinear(fogColor);
        f = f / max(maxOf(f), 0.02) * min(maxOf(f) * 1.5, 0.5);
#if END_SKY == 1
        vec3 endLight = endGlow(endPhase(frameTimeCounter)) * 0.85 + vec3(0.012, 0.016, 0.020);
#else
        vec3 endLight = vec3(0.055, 0.020, 0.150);
#endif
        // Crimson air. The blue and grey valleys keep a trace of their own colour.
        vec3 hue = f / max(maxOf(f), 1e-3);
        float red = smoothstep(0.1, 0.6, hue.r - max(hue.g, hue.b));
        f = mix(hue * 0.30, vec3(0.56, 0.040, 0.034), mix(0.32, 1.0, red));
        f = mix(f, endLight, endDim);
        for (int i = 0; i < M_COUNT; i++) put(i, f * 0.35);
        imageStore(mood_img, ivec2(M_SUN, 0), vec4(0.0)); put(M_MOON, vec3(0.0));
        put(M_AMB_UP, mix(f * 1.70 + vec3(0.090, 0.045, 0.055), f * 2.2 + 0.05, endDim));
        put(M_AMB_SIDE, mix(f * 2.10 + vec3(0.080, 0.035, 0.045), f * 1.8 + 0.03, endDim));
        put(M_ZENITH, f * 0.10); put(M_MID, f * 0.3); put(M_HORIZON, f * 0.9); put(M_GLOW, vec3(0.0));
        put(M_WATER_DEEP, vec3(0.002, 0.03, 0.12)); put(M_WATER_SHALLOW, vec3(0.01, 0.2, 0.3));
        imageStore(mood_img, ivec2(M_WEIGHTS, 0), vec4(0.0));
        return;
    }
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float y = sunDir.y;
    float night = smoothstep(-0.04, -0.20, y);
#if DAY_SKY == 1 && SKY_LIFE > 0
    if (night < 0.9) writeLife(cameraPosition, frameTimeCounter);               // the ocean is gone at night
#endif
    float day = smoothstep(0.40, 0.68, y);
#if DAY_LOOK == 1
    day = 0.0;
#elif DAY_LOOK == 2
    day = smoothstep(0.06, 0.20, y);
#endif
    float dusk = smoothstep(0.13, -0.05, y);
    float phase = 0.55 + 0.45 * abs(float(moonPhase) - 4.0) / 4.0;
    for (int i = 0; i < M_COUNT; i++) {
        vec3 noon = mix(DAY[i], NOON[i], SUMMER);
        vec3 c = mix(mix(GOLD[i], noon, day), DUSK[i], dusk);
        c = mix(c, NIGHT[i] * NIGHT_BRIGHTNESS, night);
        if (i == M_SUN) c = mix(mix(GOLD[i], noon, day), DUSK[i], dusk) * smoothstep(-0.03, 0.05, y) * SUN_STRENGTH;
        if (i == M_MOON) c = NIGHT[i] * NIGHT_BRIGHTNESS * smoothstep(0.03, 0.12, -y) * phase * MOON_STRENGTH;
#if DAY_SKY == 1
        // All light has passed through the ocean above.
        if (i == M_SUN) c *= mix(vec3(1.0), vec3(0.74, 0.98, 0.98), 1.0 - night);
        if (i == M_AMB_UP || i == M_AMB_SIDE) c *= mix(vec3(1.0), vec3(0.62, 1.00, 0.92), 1.0 - night);
#endif
        if (WOOD > 0.0) {
            vec3 e = WOOD_MOOD[i] * mix(1.0, 0.50, night);
            if (i == M_SUN) e *= smoothstep(-0.03, 0.05, y);
            if (i == M_MOON) e *= smoothstep(0.03, 0.12, -y);
            c = mix(c, e, WOOD * 0.94);
        }
        if (JUNG > 0.0) {
            // Warm, creamy sun; teal shade; a brighter, greener moon; clear turquoise water.
            vec3 e = c;
            float l = dot(c, vec3(0.25, 0.5, 0.25));
            if (i == M_SUN) e = c * vec3(1.10, 1.06, 0.74);
            if (i == M_MOON) e = maxOf(c) * vec3(0.30, 1.00, 1.15) * 2.2;
            if (i == M_AMB_UP) e = l * vec3(0.40, 1.15, 0.90) * mix(1.25, 2.6, night);
            if (i == M_AMB_SIDE) e = l * vec3(0.30, 1.00, 0.94) * mix(1.25, 2.6, night);
            if (i == M_WATER_DEEP) e = mix(c, maxOf(c) * vec3(0.01, 0.50, 0.62), 0.7);
            if (i == M_WATER_SHALLOW) e = mix(c, maxOf(c) * vec3(0.05, 1.00, 0.92), 0.7);
            c = mix(c, e, JUNG);
        }
        // The northern lights shine on the land, too: green and teal, slowly swelling and fading.
        if (i == M_AMB_UP || i == M_AMB_SIDE) c += mix(vec3(0.015, 0.290, 0.130), vec3(0.060, 0.190, 0.240), 0.5 + 0.5 * sin(frameTimeCounter * 0.07))
            * auroraAmount(sunDir) * night * AURORA * (0.85 + 0.15 * sin(frameTimeCounter * 0.31)) * (i == M_AMB_UP ? 1.0 : 0.6);
        // Rain: a deep, moody slate blue instead of grey.
        if (rainStrength > 0.0) {
            float l = dot(c, vec3(0.25, 0.5, 0.25));
            vec3 wet = i == M_SUN || i == M_MOON ? c * 0.10 : l * vec3(0.42, 0.62, 1.05) * 0.75;
            if (i == M_WATER_DEEP || i == M_WATER_SHALLOW) wet = c * 0.6;
            c = mix(c, wet, rainStrength);
        }
        put(i, c);
    }
    // How strong the northern lights are, for the clouds: they make room.
    imageStore(mood_img, ivec2(M_SUN, 0), vec4(imageLoad(mood_img, ivec2(M_SUN, 0)).rgb, auroraAmount(sunDir) * min(AURORA, 1.0)));
    day *= 1.0 - WOOD;
    imageStore(mood_img, ivec2(M_WEIGHTS, 0), vec4(night, 1.0 - day, day, rainStrength));
}
