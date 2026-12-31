// SnyderX - particles, rain and snow, translucent items: lit by the sky, the sun or moon, and the coloured light volume.
// PROG_WEATHER makes rain and snow catch the light around them.
#ifdef PROG_PARTICLES
#define VOXEL_SAMPLER
#endif
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/fog.glsl"
#ifdef PROG_PARTICLES
#include "/lib/bioglow.glsl"
#include "/lib/portal.glsl"
uniform float frameTimeCounter;
#endif

in vec2 texcoord;
in vec2 lmcoord;
in vec4 glcolor;
in vec3 normal;
in vec3 playerPos;

uniform sampler2D gtexture;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform float rainStrength;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
    vec4 c = texture(gtexture, texcoord) * glcolor;
    if (c.a < 0.02) discard;
    vec3 albedo = srgbToLinear(c.rgb);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    vec3 lightColor = sunDir.y > 0.0 ? sunlight() : moonlight();
    float night = moodWeights().x;
    float inside;
    vec3 lamps = volumeLight(playerPos, inside);
    lamps += vanillaBlockLight(lmcoord.x) * (1.0 - inside);
    float sky = sq(lmcoord.y);
#ifdef PROG_WEATHER
    // Rain streaks: thin water, mostly lit from around (sky and lamps), glinting where light comes from behind.
    vec3 sun = lightColor * shadowSimple(playerPos) * 0.4;
    vec3 light = skyAverage() * 2.2 * max(sky, 0.25) + lamps * 1.6 + sun;
    float alpha = c.a * 0.16;
    outColor = vec4(light * mix(vec3(1.0), albedo, 0.3), alpha);
#else
    vec3 sun = lightColor * shadowSimple(playerPos + normalize(normal) * 0.1) * 0.6;
    float open = HAS_SKY ? smoothstep(0.0, 0.2, lmcoord.y) : 1.0;           // 0 in a cave: no trace of the hour there
    vec3 light = mix(vec3(0.050, 0.060, 0.090), skyIrradianceUp() * max(sky, 0.2) * 0.8 + skyAverage() * 0.5 + sun, open) + lamps;
    vec3 color = albedo * light * INV_PI;
    // Fully lit particles (flames, lava sparks, glowing dust) shine by themselves.
    if (lmcoord.x > 0.99) color += albedo * smoothstep(0.5, 0.9, maxOf(albedo)) * 3.0;
    float airT = exp(-fogDensityFar(cameraPosition.y, rainStrength, night) * open * length(playerPos));
    color = color * airT + skyAverage() * (1.0 - airT) * 0.85;
#ifdef PROG_PARTICLES
    // The dark smoke over an End portal becomes coloured sparks.
    if (maxOf(c.rgb) < 0.45 && maxOf(c.rgb) - minOf(c.rgb) < 0.02 && length(playerPos) < 40.0) {
        vec2 m; bool over = false;
        for (int i = 0; i < 3 && !over; i++) over = portalCentre(playerPos - vec3(0.0, float(i), 0.0), m);
        if (endDim > 0.5 && length(playerPos.xz + cameraPosition.xz - 0.5) < 4.0) over = true;
        if (over) color = rainbow(valueNoise3((playerPos + cameraPosition) * 1.3) * 2.0 + frameTimeCounter * 0.1) * 1.3 + 0.12;
    }
#endif
    outColor = vec4(color, c.a);
#endif
}
