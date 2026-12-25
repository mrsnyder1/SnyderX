// SnyderX - the air: a thin luminous haze, thicker near the ground, that carries light shafts and the glow of lamps.
#ifndef FOG_GLSL
#define FOG_GLSL
#include "/lib/common.glsl"

const float FOG_RANGE = 120.0;

// Clear air in the Overworld; rain brings some mist. The Nether and the End keep their own air.
float hazeAmount(float rain) { return HAS_SKY ? mix(DISTANT_HAZE, max(DISTANT_HAZE, 0.5), rain) : 1.0; }

float fogDensityAt(vec3 worldPos, float rain, float night, float time) {
    float h = worldPos.y - 63.0;
    float ground = 0.0016 * exp(-max(h, 0.0) / 22.0) * (1.0 + 0.6 * night);
    float d = (ground + 0.00035) * FOG_DENSITY * (1.0 + 2.5 * rain);
    float n = valueNoise3(worldPos * vec3(0.04, 0.08, 0.04) + vec3(time * 0.20, -time * 0.04, time * 0.10));
    return d * (0.35 + 1.3 * n);
}
float fogDensityFar(float camY, float rain, float night) {
    float ground = 0.0016 * exp(-max(camY - 63.0, 0.0) / 22.0) * (1.0 + 0.6 * night);
    return (ground * 0.5 + 0.00035) * FOG_DENSITY * (1.0 + 2.5 * rain) * hazeAmount(rain);
}
#endif
