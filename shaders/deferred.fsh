#version 430 compatibility
// SnyderX - volumetric fog, ray marched at half resolution (scale.deferred = 0.5).
// Out: colortex5 = in-scattered light (rgb) and transmittance (a), up to the first opaque surface or FOG_RANGE.
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/fog.glsl"
#include "/lib/underwater.glsl"
#include "/lib/skylight.glsl"
#include "/lib/wood.glsl"
#include "/lib/jungle.glsl"

in vec2 texcoord;
uniform sampler2D depthtex0;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform int frameCounter;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

/* RENDERTARGETS: 5,10 */
layout(location = 0) out vec4 fogOut;
layout(location = 1) out vec4 auroraOut;       // the northern lights: soft enough for half resolution

vec3 northern() {
    vec4 w = moodWeights();
    float night = w.x * (1.0 - w.w);
    if (night <= 0.01) return vec3(0.0);
    vec3 dir = normalize(viewToPlayer(screenToView(texcoord, 1.0)));
    if (dir.y < 0.0) return vec3(0.0);
    vec2 o = 4.0 / screenSize();               // also just behind the edges of the land, for smooth upsampling
    float far = max(max(texture(depthtex0, texcoord + o).r, texture(depthtex0, texcoord - o).r),
                    max(texture(depthtex0, texcoord + vec2(o.x, -o.y)).r, texture(depthtex0, texcoord + vec2(-o.x, o.y)).r));
    if (max(far, texture(depthtex0, texcoord).r) < 1.0) return vec3(0.0);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    return auroraLight(dir, sunDir, frameTimeCounter, ign(gl_FragCoord.xy, frameCounter), 20) * night;
}

void main() {
    auroraOut = vec4(northern(), 1.0);
    float depth = texture(depthtex0, texcoord).r;
    vec3 viewPos = screenToView(texcoord, depth);
    vec3 playerPos = viewToPlayer(viewPos);
    float dist = depth >= 1.0 ? FOG_RANGE : min(length(playerPos), FOG_RANGE);
    vec3 dir = normalize(playerPos);
    if (isEyeInWater == 1 && HAS_SKY) {
        // Under water: beams that the waves focus, marched through the shadow map.
        vec3 sd = normalize(mat3(gbufferModelViewInverse) * sunPosition), ld = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
        vec3 lc = sd.y > 0.0 ? underwaterLight(sunlight()) * mix(0.55, 1.0, smoothstep(0.05, 0.40, sd.y)) : moonlight() * 2.0;
        float end = min(depth >= 1.0 ? 48.0 : length(playerPos), 48.0);
        if (dir.y > 0.01 && cameraPosition.y < SEA_LEVEL) end = min(end, (SEA_LEVEL - cameraPosition.y) / dir.y);
        float dth = ign(gl_FragCoord.xy, frameCounter), ds = end / float(FOG_STEPS);
        vec3 sum = vec3(0.0);
        for (int i = 0; i < FOG_STEPS; i++) {
            float t = (float(i) + dth) * ds;
            vec3 p = dir * t, wp = p + cameraPosition;
            float c = caustics(vec3(wp.x, SEA_LEVEL - (SEA_LEVEL - wp.y), wp.z), ld, frameTimeCounter);
            sum += shadowSimple(p) * (0.10 + 1.6 * c * c) * waterTransmittance(t + max(SEA_LEVEL - wp.y, 0.0)) * ds;
        }
        float mu = dot(dir, normalize(ld + vec3(0.0, 0.5, 0.0)));
        fogOut = vec4(sum * lc * vec3(0.35, 0.85, 1.0) * 0.011 * (0.35 + 1.4 * pow(saturate(mu * 0.5 + 0.5), 4.0)) * LIGHT_SHAFTS, 1.0);
        return;
    }
    if (depth < 0.56 || isEyeInWater != 0 || FOG_DENSITY <= 0.0) { fogOut = vec4(0.0, 0.0, 0.0, 1.0); return; }

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    vec3 lightColor = sunDir.y > 0.0 ? sunlight() : moonlight();
    float eyeSky = float(HAS_SKY) * float(eyeBrightnessSmooth.y) / 240.0;
    float outside = HAS_SKY ? smoothstep(0.0, 0.12, eyeSky) : 1.0;         // no sun, night or rain in the air of a cave
    float night = moodWeights().x * outside;
    float rain = rainStrength * outside;
    lightColor *= outside;
    vec3 ambient = skyAverage() * mix(0.15, 1.0, eyeSky);
    float phase = phaseMie(dot(dir, lightDir)) * LIGHT_SHAFTS;

    // In clear air only the beams of the sun and the glow around lamps stay.
    float haze = hazeAmount(rain);
    float mist = woodMistAmount(eyeSky) * DARK_FOREST;
    float jungle = jungleMistAmount(eyeSky) * JUNGLE;
    vec3 jungleShade = skyIrradianceSide() * vec3(0.16, 0.22, 0.25), jungleSun = lightColor * (0.42 + 1.3 * phaseMie(dot(dir, lightDir))) * (1.0 - 0.85 * rain);
    vec3 mistLight = mood(M_HORIZON) * vec3(1.15, 0.98, 0.92);
    float dither = ign(gl_FragCoord.xy, frameCounter);
    int steps = FOG_STEPS;
    // Samples bunch up near the camera where detail matters.
    vec3 scatter = vec3(0.0);
    float T = 1.0;
    float prevT = 0.0;
    for (int i = 0; i < steps; i++) {
        float u = (float(i) + dither) / float(steps);
        float t = dist * u * u;
        float ds = t - prevT;
        prevT = t;
        vec3 p = dir * t;
        float sigma = fogDensityAt(p + cameraPosition, rain, night, frameTimeCounter);
        if (sigma <= 1e-6 && mist <= 0.0 && jungle <= 0.0) continue;
        vec3 lit = shadowSimple(p);
        vec3 sun = lightColor * lit * phase;
#if DAY_SKY == 1
        if (HAS_SKY && night < 1.0 && maxOf(sun) > 0.0) sun *= mix(1.0, 0.10 + 3.0 * skyCaustics(p + cameraPosition, lightDir, frameTimeCounter, true), min(SKY_CAUSTICS, 1.0) * (1.0 - night) * (1.0 - rain));
#endif
        float inside;
        vec3 lamp = volumeLight(p, inside) * (IN_NETHER ? 0.06 : 0.35) * LAMP_HAZE;
        vec3 S = sun * mix(0.5, 1.0, haze) + ambient * 0.9 * haze + lamp;
        float stepT = exp(-sigma * ds);
        scatter += T * S * (1.0 - stepT);
        if (mist > 0.0) {
            // The forest's own mist, brighter where moonlight falls through the leaves.
            float mt = exp(-woodMist(p + cameraPosition, p.y, t, frameTimeCounter) * mist * ds);
            scatter += T * (mistLight * (0.75 + 1.5 * lit) + lamp * 0.5) * (1.0 - mt);
            T *= mt;
        }
        if (jungle > 0.0) {
            // Real sunlight breaks up into shafts; a few find their way where the shadow map sees only leaves.
            vec3 wp = p + cameraPosition;
            float shaft = jungleShaft(wp, lightDir, frameTimeCounter);
            vec3 beam = lit * (0.05 + 1.15 * shaft) + (1.0 - lit) * shaft * 0.75;
            float mt = exp(-jungleMist(wp, p.y, t, frameTimeCounter) * jungle * ds);
            scatter += T * (jungleShade + jungleSun * beam + lamp * 0.5) * (1.0 - mt);
            T *= mt;
        }
        T *= mix(1.0, stepT, haze);
        if (T < 0.01) break;
    }
    fogOut = vec4(scatter, T);
}
