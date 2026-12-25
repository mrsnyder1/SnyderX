// SnyderX - the jungle: shafts of sunlight falling through the canopy into teal mist, deep mossy greens, golden sparks.
// JUNG is 0 outside the biome and fades in when you walk into it.
#ifndef JUNGLE_GLSL
#define JUNGLE_GLSL
#include "/lib/common.glsl"

// Jungle grass has greens of its own: (89,201,60) and, at the thin edges, (100,199,63).
float jungleTint(vec3 tint) {
    if (JUNGLE <= 0.0) return 0.0;
    return min(JUNGLE, 1.0) * smoothstep(0.075, 0.025, min(length(tint - vec3(0.349, 0.788, 0.235)), length(tint - vec3(0.392, 0.780, 0.247))));
}
// Moss: golden green on the humps, deep and cool in between. sRGB.
vec3 jungleGround(vec3 c, vec3 wp) {
    float a = valueNoise(wp.xz / 5.0 + 13.0) * 0.6 + valueNoise(wp.xz / 1.4 + 5.0) * 0.4;
    vec3 t = mix(vec3(0.20, 0.44, 0.24), vec3(0.50, 0.68, 0.16), smoothstep(0.34, 0.68, a));
    return saturate(t * (0.12 + 1.45 * luminance(c)));
}

#ifndef VOXY_PATCH
uniform float jungDim;
#define JUNG (jungDim * min(JUNGLE, 1.0) * float(HAS_SKY))

// Mist lies below the canopy; in clearings and above the crowns the view stays clear.
float jungleMistAmount(float eyeSky) { return JUNG * smoothstep(0.02, 0.35, eyeSky) * smoothstep(0.995, 0.88, eyeSky); }
float jungleMist(vec3 wp, float h, float dist, float time) {
    float n = valueNoise3(wp * vec3(0.06, 0.09, 0.06) + vec3(time * 0.12, -time * 0.03, time * 0.05));
    return 0.030 * smoothstep(2.0, 20.0, dist) * exp(-max(h - 6.0, 0.0) / 16.0) * (0.35 + 1.3 * n);
}
// Gaps in the canopy, seen along the light: 1 in the middle of a shaft. They stand on the ground, not on the far origin
// of the world, so they stay in place while the sun moves.
float jungleShaft(vec3 wp, vec3 lightDir, float time) {
    vec2 p = wp.xz - lightDir.xz / max(lightDir.y, 0.30) * (wp.y - 70.0);
    float n = valueNoise(p / 9.0 + time * 0.008) * 0.66 + valueNoise(p / 2.3 + vec2(7.0, 3.0) - time * 0.02) * 0.34;
    return smoothstep(0.55, 0.72, n);
}
#endif
#endif
