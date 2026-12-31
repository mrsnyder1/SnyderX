// SnyderX - water and glass, shaded in one go: what is behind them (bent by refraction, absorbed or tinted), what they
// reflect (screen, voxel world, sky; the Fresnel effect decides how much), and highlights from the sun or moon.
// Blending is off: this writes the final colour of the pixel, using the lit opaque scene in colortex4 as background.
#define VOXEL_SAMPLER
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/reflect.glsl"
#include "/lib/fog.glsl"
#include "/lib/water.glsl"
#define RIP_SAMPLE
#include "/lib/ripples.glsl"
#include "/lib/clouds.glsl"
#include "/lib/underwater.glsl"

in vec2 texcoord;
in vec2 lmcoord;
in vec4 glcolor;
in vec3 normal;
in vec3 playerPos;
in vec3 blockCenter;
flat in int matId;

uniform sampler2D gtexture;
uniform sampler2D colortex4;
uniform sampler2D depthtex1;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform int frameCounter;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

vec3 envReflection(vec3 R, vec3 origin, vec3 N, float lmSky, vec3 lightDir, vec3 lightColor, vec3 sunDir, float night, float dither) {
    vec3 viewPos = playerToView(origin);
    vec3 viewR = mat3(gbufferModelView) * R;
    vec3 ss = traceScreen(depthtex1, viewPos + mat3(gbufferModelView) * N * 0.02, viewR, dither, REFLECTION_STEPS);
    vec3 env = vec3(0.0);
    float found = 0.0;
    if (ss.z > 0.5) { env = texture(colortex4, ss.xy).rgb; found = screenEdgeFade(ss.xy); }
    if (found < 0.999) {
        vec3 fallback;
        float t; vec3 hn; uint vox;
        bool hit = false;
#ifdef VOXEL_REFLECTIONS
        hit = traceVoxels(origin + N * 0.02, R, 96.0, t, hn, vox);
#endif
        if (hit) {
            fallback = shadeVoxelHit(origin + R * t, hn, vox, lightDir, lightColor, sq(lmSky));
            float ft = exp(-fogDensityFar(cameraPosition.y, rainStrength, night) * (HAS_SKY ? smoothstep(0.0, 0.2, lmSky) : 1.0) * t);
            fallback = fallback * ft + skyAverage() * (1.0 - ft) * 0.6;
        } else fallback = skyPanorama(R) * smoothstep(0.3, 0.9, lmSky);
        env = mix(fallback, env, found);
    }
    return env;
}

// Foam, glowing surf, waterfalls and glitter.
vec3 waterMagic(vec3 wp, vec3 flatN, vec3 N, vec3 R, vec3 V, vec3 lightDir, vec3 lightColor, vec3 sunVis, vec3 ambient, vec4 w, float skyVis, float dist, vec4 wake) {
    vec3 sum = vec3(0.0);
    float time = frameTimeCounter, night = w.x * float(HAS_SKY) * skyVis;
    vec2 foam;
    if (flatN.y > 0.5) {
        foam = surf(wp.xz, shoreDistance(wp - cameraPosition), time);
        if (wake.z > 0.01 || dot(wake.xy, wake.xy) > 0.01) {
            // Churned water behind a boat: dense at first, then it tears into lace. Steep little waves break too.
            vec2 q = wp.xz + (vec2(valueNoise(wp.xz * 1.7 + time * 0.15), valueNoise(wp.xz * 1.7 + 31.0 - time * 0.12)) - 0.5) * 0.7;
            float net = max(lace(q * 3.1), lace(q * 6.7 + 3.0) * 0.75);
            float froth = fbm(wp.xz * 3.7 + time * 0.1, 4);
            float churn = smoothstep(0.30, 1.0, wake.z * (0.35 + 0.95 * froth) + 0.30 * net * saturate(wake.z * 2.0)) * 0.9;
            float crest = smoothstep(0.30, 0.75, length(wake.xy)) * (0.35 + 0.65 * net);
            foam = max(foam, vec2(churn, crest * 0.45 + churn * churn * 0.25));
        }
    }
    else {
        // Falling water: long white threads.
        vec2 p = vec2(dot(wp, abs(flatN.zyx) * vec3(1.0, 0.0, 1.0)), wp.y);
        float a = valueNoise(vec2(p.x * 3.1, p.y * 0.35 + time * 2.6)), b = valueNoise(vec2(p.x * 7.7 + 9.0, p.y * 0.6 + time * 4.1));
        foam = vec2((0.22 + smoothstep(0.30, 0.80, a * 0.6 + b * 0.5) * 0.75), smoothstep(0.75, 1.0, a * 0.6 + b * 0.5) * 0.5) * SURF_FOAM;
    }
    vec3 lit = (lightColor * sunVis * (0.35 + 0.65 * max(dot(N, lightDir), 0.0)) + ambient) * INV_PI;
    sum += lit * (flatN.y > 0.5 ? 0.85 : 1.25) * saturate(foam.x * 1.1 + foam.y) * mix(1.0, 0.25, night);
    // The glow of the sea at night: electric blue, almost white where a wave breaks.
    float g = foam.x * 0.85 + foam.y * 1.5;
    sum += (vec3(0.004, 0.085, 1.00) * g * 2.3 + vec3(0.20, 0.62, 1.00) * pow(foam.y, 1.5) * 2.2 + vec3(0.10, 0.40, 1.0) * sq(foam.x) * 0.9) * night * GLOW_SURF;
    if (flatN.y > 0.5 && WATER_GLITTER > 0.0) {
        float toLight = pow(saturate(dot(R, lightDir) * 0.5 + 0.5), 10.0);
        vec3 sp = glitter(wp.xz, dist, time);
        vec3 power = lightColor * maxOf(sunVis) * (0.10 + 1.7 * toLight) * mix(0.75, 3.0, night);
        float noon = summer();
        sum += sp * power * WATER_GLITTER * smoothstep(400.0, 60.0, dist) * (1.0 - 0.75 * noon);
        if (noon > 0.001) sum += sunSparks(wp.xz, wp - cameraPosition, time) * maxOf(sunVis) * noon * WATER_GLITTER * 2.6 * smoothstep(1200.0, 300.0, dist);
        sum += sp * vec3(0.02, 0.22, 1.0) * 0.22 * night * GLOW_SURF * smoothstep(0.55, 0.8, valueNoise(wp.xz * 0.06 + time * 0.02));
    }
    return sum;
}

void main() {
    vec4 tex = texture(gtexture, texcoord);
    vec4 albedo = tex * glcolor;
    int id = matId;
    vec2 screenUv = gl_FragCoord.xy / screenSize();
    float dist = length(playerPos);
    vec3 V = -playerPos / dist;
    vec3 N = normalize(gl_FrontFacing ? normal : -normal);
    vec3 flatN = N;
    float lmSky = lmcoord.y;
    vec3 worldPos = playerPos + cameraPosition;
    float dither = ign(gl_FragCoord.xy, frameCounter);

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    vec3 lightColor = sunDir.y > 0.0 ? sunlight() : moonlight();
    vec4 weights = moodWeights();
    float night = weights.x;

    bool water = id == ID_WATER;
    float openAir = HAS_SKY ? smoothstep(0.0, 0.2, lmSky) : 1.0;            // 0 in a cave: no trace of the hour there
    bool glass = isGlass(id);
    bool pane = id == ID_GLASS_PANE || id == ID_STAINED_PANE;

    // ---- Surface normal ----
    if (water && N.y < -0.5) N = -waveNormal(worldPos.xz, frameTimeCounter);      // seen from below
    else if (water && N.y > 0.5) {
        N = waveNormal(worldPos.xz, frameTimeCounter);
        if (rainStrength > 0.01) N = normalize(mix(N, rainRipples(worldPos, frameTimeCounter), rainStrength * 0.6));
    } else if (water) {
        vec3 wn = waveNormal(worldPos.xz + worldPos.y, frameTimeCounter);
        N = normalize(N + (wn - vec3(0.0, 1.0, 0.0)) * 0.6);
    }
    vec4 wake = vec4(0.0);
    if (water && abs(flatN.y) > 0.5 && BOAT_WAKE > 0.0) {
        float inHull;
        wake = ripples(playerPos, inHull);
        // A boat is dry inside. Only where the boat itself (or who sits in it) is right behind the water: beside it the
        // water has to reach the planks.
        if (inHull > 0.45 && flatN.y > 0.5 && isEyeInWater == 0) {
            ivec2 q = ivec2(gl_FragCoord.xy);
            if (texelFetch(colortex4, q, 0).a < 0.5 && sceneLinear(screenUv, texelFetch(depthtex1, q, 0).r) - linearDepth(gl_FragCoord.z) < 1.6) discard;
        }
        N = normalize(N - vec3(wake.x, 0.0, wake.y) * 1.5 * sign(flatN.y));
    }
    float NoV = max(dot(N, V), 0.02);

    // ---- What lies behind, refracted ----
    float opaqueDepth = texture(depthtex1, screenUv).r;
    float thickness = sceneLinear(screenUv, opaqueDepth) - linearDepth(gl_FragCoord.z);
    float strength = water ? 0.035 * saturate(thickness * 0.5) : pane ? 0.0015 : glass ? 0.012 : 0.02;
    vec3 viewN = mat3(gbufferModelView) * (N - flatN * (water ? 0.0 : 0.6));
    vec2 refrUv = screenUv - viewN.xy * strength / max(1.0, dist * 0.05);
    float refrDepth = texture(depthtex1, refrUv).r;
    if (refrDepth < gl_FragCoord.z || any(lessThan(refrUv, vec2(0.0))) || any(greaterThan(refrUv, vec2(1.0)))) { refrUv = screenUv; refrDepth = opaqueDepth; }
    vec3 behind = texture(colortex4, refrUv).rgb;
    float behindThick = max(sceneLinear(refrUv, refrDepth) - linearDepth(gl_FragCoord.z), 0.0);

    // ---- Glass blocks: the edges of a pane of thick glass catch the light. Edges between two glass blocks vanish. ----
    float glassEdge = 0.0;
    if (id == ID_GLASS || id == ID_STAINED || id == ID_TINTED) {
        vec3 local = playerPos - blockCenter;   // -0.5..0.5 inside the block
        vec3 a = abs(flatN);
        vec2 uvF = a.x > 0.5 ? local.yz : a.y > 0.5 ? local.xz : local.xy;
        ivec3 cell = ivec3(floor(playerToVoxel(blockCenter)));
        ivec3 ax1 = a.x > 0.5 ? ivec3(0, 1, 0) : ivec3(1, 0, 0);
        ivec3 ax2 = a.z > 0.5 ? ivec3(0, 1, 0) : ivec3(0, 0, 1);
        vec4 open = vec4(!isGlass(voxelId(readVoxel(cell + ax1))), !isGlass(voxelId(readVoxel(cell - ax1))),
                         !isGlass(voxelId(readVoxel(cell + ax2))), !isGlass(voxelId(readVoxel(cell - ax2))));
        vec4 dEdge = vec4(0.5 - uvF.x, 0.5 + uvF.x, 0.5 - uvF.y, 0.5 + uvF.y);
        vec4 e = (1.0 - smoothstep(0.0, 0.055, dEdge)) * open;
        glassEdge = max(max(e.x, e.y), max(e.z, e.w));
    }

    // ---- How much passes, how much reflects ----
    float eta = water ? (isEyeInWater == 1 ? 1.333 : 1.0 / 1.333) : 1.0 / 1.5;
    float F = fresnelDielectric(NoV, eta);
    // Glass has two surfaces (front and back): both reflect.
    if (!water) F = 2.0 * F / (1.0 + F);
    F = mix(F, max(F, 0.45), glassEdge);
    vec3 transmit;
    vec3 surface = vec3(0.0);    // light scattered by the material itself
    float specAmount = 1.0;

    vec3 albedoLin = srgbToLinear(albedo.rgb);
    float skyVis = sq(lmSky);
    vec3 ambient = skyIrradiance(N) * skyVis + blockLight(playerPos, flatN, lmcoord.x);
    vec3 sunVis = vec3(0.0);
    float NoL = dot(flatN, lightDir);
    if (NoL > 0.0) sunVis = shadowSimple(playerPos + flatN * 0.05) * smoothstep(0.0, 0.25, lmSky);

    if (water) {
        if (isEyeInWater == 1) {
            transmit = behind;
            // The whole sky, squeezed into a round window overhead.
            vec3 bent = refract(-V, N, 1.333);
            if (isSky(refrUv, refrDepth) && HAS_SKY && bent.y > 0.0) transmit = skyPanorama(bent) + min(sunDisc(bent, sunDir), vec3(6.0)) * 0.6;
        } else {
            vec3 absorb = mix(vec3(0.62, 0.115, 0.075), vec3(0.80, 0.20, 0.09), mix(0.5, night, openAir));
            float th = max(behindThick, 0.0);
            vec3 T = exp(-absorb * th);
            // Turquoise over the shallows, ultramarine over the deep.
            float shallow = exp(-th * 0.085);
            vec3 deep = mix(mood(M_WATER_DEEP), mood(M_WATER_SHALLOW), shallow) * (0.25 + 0.75 * skyVis) * (0.65 + 0.35 * maxOf(sunVis));
            deep = mix(mix(vec3(0.0004, 0.0060, 0.0190), vec3(0.0010, 0.0280, 0.0400), shallow), deep, openAir);
            deep += vec3(0.02, 0.10, 0.12) * blockLight(playerPos, flatN, lmcoord.x) * 0.2;
            // At midday the swell plays between ultramarine and turquoise, like brush strokes.
            float noonSea = summer() * openAir;
            if (noonSea > 0.001) deep *= mix(1.0, 0.72 + 0.62 * valueNoise(worldPos.xz * vec2(0.035, 0.11) + frameTimeCounter * 0.05), noonSea);
            transmit = behind * T + deep * (1.0 - T);
            // Waves of a boat: the side towards the light is bright, the other dark, and crests let more light through.
            if (dot(wake, wake) > 1e-5) {
                vec2 l = lightDir.xz / max(length(lightDir.xz), 0.2);
                transmit *= clamp(1.0 - dot(wake.xy, l) * 1.6 + wake.w * 3.0, 0.45, 1.9);
            }
        }
    } else if (glass) {
        if (id == ID_TINTED) transmit = behind * 0.10;
        else if (id == ID_STAINED || id == ID_STAINED_PANE) {
            vec3 tint = albedoLin / max(maxOf(albedoLin), 0.04);
            tint = mix(vec3(1.0), tint, 0.85);
            transmit = behind * tint * (1.0 - 0.25 * albedo.a);
            surface = albedoLin * (ambient + lightColor * sunVis * max(NoL, 0.0)) * INV_PI * albedo.a * 0.25;
        } else {
            // Soda-lime glass: a faint green that deepens where you look through it at a slant.
            float path = (pane ? 0.35 : 1.0) / max(abs(dot(flatN, V)), 0.15);
            transmit = behind * pow(vec3(0.935, 0.975, 0.958), vec3(path));
#if GLASS_FRAMES == 1
            float smudge = albedo.a;
#else
            // Keep a trace of the texture's streaks: the smudges and scratches that tell you glass is there.
            float smudge = albedo.a * 0.10;
#endif
            surface = albedoLin * (ambient + lightColor * sunVis * max(NoL, 0.0)) * INV_PI * smudge;
            transmit *= 1.0 - smudge * 0.8;
        }
    } else if (id == ID_ICE) {
        transmit = behind * mix(vec3(0.75, 0.88, 0.98), vec3(1.0), 0.3);
        surface = albedoLin * (ambient + lightColor * sunVis * max(NoL, 0.0)) * INV_PI * 0.25;
    } else if (id == ID_SLIME || id == ID_HONEY) {
        vec3 tint = albedoLin / max(maxOf(albedoLin), 0.04);
        transmit = behind * tint * 0.65;
        surface = albedoLin * (ambient + lightColor * sunVis * max(NoL, 0.0)) * INV_PI * 0.35;
    } else if (id == ID_PORTAL) {
        transmit = behind * 0.35;
        surface = albedoLin * vec3(0.9, 0.4, 1.4) * 2.2;
        specAmount = 0.3;
    } else {
        // Anything else that is translucent: plain lit surface over the background.
        if (albedo.a < 0.02) discard;
        vec3 lit = albedoLin * (ambient + lightColor * sunVis * max(NoL, 0.0)) * INV_PI;
        transmit = behind * (1.0 - albedo.a);
        surface = lit * albedo.a;
        specAmount = 0.15;
    }

    // ---- Reflection ----
    vec3 R = reflect(-V, N);
    if (water && dot(R, flatN) < 0.0) R = reflect(R, flatN);
    vec3 reflection = vec3(0.0);
#if REFLECTIONS == 1
    if (isEyeInWater == 1 && water) {
        // Beyond the window the surface is a mirror of the water and the ground below.
        float open = float(eyeBrightnessSmooth.y) / 240.0;
        reflection = waterGlow(R, sunDir, cameraPosition.y, open);
        vec3 ss = traceScreen(depthtex1, playerToView(playerPos + flatN * 0.03), mat3(gbufferModelView) * R, dither, REFLECTION_STEPS);
        if (ss.z > 0.5) {
            float far2 = length(viewToPlayer(sceneToView(ss.xy, texture(depthtex1, ss.xy).r)) - playerPos);
            vec3 T = waterTransmittance(far2);
            reflection = mix(reflection, texture(colortex4, ss.xy).rgb * T + reflection * (1.0 - T), screenEdgeFade(ss.xy));
        }
        // Sparks that gather under the surface.
        if (SEA_GLOW > 0.0) surface += glitter(worldPos.xz * 0.6, dist, frameTimeCounter * 0.45) * vec3(0.12, 1.0, 0.66) * 0.35 * SEA_GLOW * seaDark(open) * smoothstep(90.0, 30.0, dist);
    }
    else reflection = envReflection(R, playerPos, flatN, lmSky, lightDir, lightColor, sunDir, night, dither);
#else
    reflection = skyPanorama(R) * smoothstep(0.3, 0.9, lmSky);
#endif

    // ---- Highlights ----
    vec3 highlight = vec3(0.0);
    if (NoL > 0.0) {
        float NoLs = max(dot(N, lightDir), 0.0);
        highlight = specularBRDF(N, V, lightDir, water ? 0.05 : 0.035, vec3(water ? 0.02 : 0.04)) * lightColor * sunVis * NoLs;
        highlight /= max(F, 0.02);   // the Fresnel term is applied below with the reflection
    }

    vec3 color = transmit * (1.0 - F * specAmount) + (reflection + highlight) * F * specAmount + surface;
    if (water && isEyeInWater != 1) color += waterMagic(worldPos, flatN, N, R, V, lightDir, lightColor, sunVis, ambient, weights, skyVis, dist, wake);

    // The air between the camera and this surface (the background already carries its own).
    float airT = isEyeInWater == 1 ? 1.0 : exp(-fogDensityFar(cameraPosition.y, rainStrength, night) * openAir * dist * 0.6);
    vec3 surfaceOnly = color - transmit * (1.0 - F * specAmount);
    color = transmit * (1.0 - F * specAmount) + surfaceOnly * airT;
    // The sea of clouds in front of distant water.
#if CLOUDS == 1 && CLOUD_SEA > 0
    if (HAS_SKY && dist > 85.0 && isEyeInWater == 0 && (cameraPosition.y > CU_BASE || dist * length(V.xz) > seaBegin(cameraPosition.y))) {
        float cd;
        vec4 cl = renderClouds(cameraPosition, -V, dist, sunDir, frameTimeCounter, dither, 40, true, cd);
        color = color * cl.a + cl.rgb;
    }
#endif
    outColor = vec4(max(color, 0.0), 1.0);
}
