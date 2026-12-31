#version 430 compatibility
// SnyderX - lighting of everything opaque: sun and moon with soft coloured shadows, sky light, ray traced coloured
// block light, glowing materials, wet streets, reflections (screen, then voxel world, then sky), and the fog.
// Out: colortex0 = lit scene (HDR), colortex4 = the same, for refraction through glass and water.
#define VOXEL_SAMPLER
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/reflect.glsl"
#include "/lib/fog.glsl"
#include "/lib/clouds.glsl"
#if DAY_SKY == 1
#include "/lib/skyocean.glsl"
#endif
#include "/lib/magic.glsl"
#include "/lib/underwater.glsl"
#include "/lib/bioglow.glsl"
#include "/lib/wood.glsl"
#include "/lib/jungle.glsl"
#include "/lib/portal.glsl"
#include "/lib/lava.glsl"
#ifdef VOXY
#include "/lib/water.glsl"
uniform sampler2D vxDepthTexOpaque;
#endif

in vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D exposure_sampler;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex5;
uniform sampler2D colortex6;
uniform sampler2D colortex8;
uniform sampler2D colortex10;
uniform sampler2D depthtex0;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform float rainStrength;
uniform float wetness;
uniform float frameTimeCounter;
uniform int frameCounter;
uniform int isEyeInWater;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform ivec2 eyeBrightnessSmooth;
uniform float nightVision;
uniform float blindness;

/* RENDERTARGETS: 0,4 */
layout(location = 0) out vec4 colorOut;
layout(location = 1) out vec4 copyOut;

// Depth aware upsampling of the half resolution fog and clouds.
void airAt(vec2 uv, float linZ, bool sky, out vec4 fog, out vec4 cloud) {
    vec2 halfRes = floor(screenSize() * 0.5), full = screenSize();
    vec2 p = uv * halfRes - 0.5;
    vec2 base = floor(p), f = p - base;
    fog = vec4(0.0); cloud = vec4(0.0);
    float wsum = 0.0;
    for (int i = 0; i < 4; i++) {
        vec2 o = vec2(i & 1, i >> 1);
        vec2 c = clamp(base + o + 0.5, vec2(0.5), halfRes - 0.5);
        float dz = texture(depthtex0, c / halfRes).r;
        float w = (o.x > 0.5 ? f.x : 1.0 - f.x) * (o.y > 0.5 ? f.y : 1.0 - f.y) + 1e-3;
        bool open = isSky(c / halfRes, dz);
        if (sky) w *= open ? 1.0 : 1e-3;
        else w *= open ? 1e-3 : 1.0 / (1e-2 + abs(sceneLinear(c / halfRes, dz) - linZ) / max(linZ, 1.0) * 20.0);
        fog += texture(colortex5, c / full) * w;
        cloud += texture(colortex8, c / full) * w;
        wsum += w;
    }
    fog /= wsum; cloud /= wsum;
}

// Shade where things meet: how much of the space right in front of a surface is filled by its surroundings.
float contactShade(vec3 viewPos, vec3 n, float dist, float dither, int count) {
    float radius = 1.1 + dist * 0.016, open = 0.0;
    float turn = dither * TAU;
    vec3 origin = viewPos + n * (0.02 + dist * 0.0015);
    for (int i = 0; i < count; i++) {
        float u = (float(i) + fract(dither * 7.13 + 0.5)) / float(count);
        float a = turn + float(i) * 2.39996, z = 1.0 - 1.7 * u, r = sqrt(max(1.0 - z * z, 0.0));
        vec3 d = normalize(vec3(cos(a) * r, sin(a) * r, z) + n * 1.02);
        vec3 p = origin + d * radius * mix(0.12, 1.0, fract(float(i) * 0.618 + dither));
        vec3 s = viewToScreen(p);
        if (p.z > -0.05 || any(lessThan(s.xy, vec2(0.0))) || any(greaterThan(s.xy, vec2(1.0)))) { open += 1.0; continue; }
        float d0 = texture(depthtex0, s.xy).r;
        float gap = d0 < 0.56 ? -1.0 : -p.z - sceneLinear(s.xy, d0);      // > 0: something lies in front of this point
        open += 1.0 - smoothstep(0.0, 0.03 + dist * 0.003, gap) * smoothstep(radius * 2.2, radius * 0.8, gap);
    }
    return open / float(count);
}

#ifdef VOXY
bool farWater(ivec2 p) {
    return texelFetch(depthtex0, p, 0).r >= 1.0 && int(texelFetch(colortex3, p, 0).a * 255.0 + 0.5) == ID_WATER
        && decodeNormal(texelFetch(colortex2, p, 0).rg).y > 0.5 && farLandRaw((vec2(p) + 0.5) / screenSize()) > 0.0;
}
// Where Voxy's levels of detail meet, its sea has hairline cracks. A pixel with open water right above and below it is one of
// them: returns the water pixel to continue the surface from, or p itself.
ivec2 sealSea(ivec2 p) {
    ivec2 top = ivec2(-1), low = ivec2(-1);
    int last = int(viewHeight) - 1;
    for (int i = 1; i <= 3 && top.x < 0; i++) if (p.y + i <= last && farWater(p + ivec2(0, i))) top = p + ivec2(0, i);
    if (top.x < 0) return p;
    for (int i = 1; i <= 3 && low.x < 0; i++) if (p.y - i >= 0 && farWater(p - ivec2(0, i))) low = p - ivec2(0, i);
    return low.x < 0 ? p : low;
}
#endif

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy), src = px;
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 viewPos = sceneToView(texcoord, depth);
#ifdef VOXY
    bool sealed = false;
    if (depth >= 1.0 && HAS_SKY && isEyeInWater == 0 && cameraPosition.y > SEA_LEVEL) {
        vec3 ray = viewToPlayer(viewPos);
        bool gap = farLandRaw(texcoord) <= 0.0 && !isSky(texcoord, depth);
        if (gap) src = px - ivec2(0, 2);                       // a crack: made of what lies below it
        if (ray.y < 0.0 && (gap || isSky(texcoord, depth) || ray.y + cameraPosition.y < SEA_LEVEL) && !farWater(px)) {
            ivec2 sea = sealSea(px);
            sealed = sea != px;
            if (sealed) {
                src = sea;
                float level = viewToPlayer(sceneToView((vec2(src) + 0.5) / screenSize(), 1.0)).y;
                viewPos = playerToView(ray * (level / ray.y));
            }
        }
    }
#else
    const bool sealed = false;
#endif
    vec3 playerPos = viewToPlayer(viewPos);
    float dist = length(playerPos);
    vec3 dir = playerPos / max(dist, 1e-4);
    vec3 V = -dir;

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    vec3 lightColor = sunDir.y > 0.0 ? sunlight() : moonlight();
    vec4 weights = moodWeights();
    float night = weights.x;
    float dither = ign(gl_FragCoord.xy, frameCounter);
    vec3 color;

    if (!sealed && isSky(texcoord, depth)) {
        vec4 fog, clouds;
        airAt(texcoord, 1e4, true, fog, clouds);
        if (HAS_SKY) {
            float moonMask;
            vec3 moon = moonDisc(dir, sunDir, moonMask) * smoothstep(-0.05, 0.05, -sunDir.y) * (1.0 - rainStrength);
            color = skyGradient(dir, sunDir) + nightSky(dir, sunDir, frameTimeCounter) * (1.0 - moonMask);
            if (coldDim > 0.0) {
                vec2 halfRes = floor(screenSize() * 0.5);
                color += texture(colortex10, clamp(texcoord * halfRes, vec2(0.75), halfRes - 0.75) / screenSize()).rgb * (1.0 - 0.6 * moonMask);
            }
            vec3 disc = sunDisc(dir, sunDir) * (1.0 - rainStrength);
#if DAY_SKY == 1
            color = oceanSky(color, cameraPosition, dir, sunDir, frameTimeCounter, dither, 1.4 / (screenSize().y * gbufferProjection[1][1]), true);
            disc *= 1.0 - oceanCover(dir);
#endif
            color += disc + moon;
        } else color = endDim > 0.5 ? endSky(dir, frameTimeCounter) : mood(M_FOG);
        color += texelFetch(colortex0, px, 0).rgb * (1.0 - rainStrength * 0.9);
        color = color * clouds.a + clouds.rgb;
        if (isEyeInWater != 1) color = color * mix(1.0, fog.a, 0.6) + fog.rgb * 0.6;
        colorOut = vec4(color, 1.0);
        copyOut = colorOut;
        return;
    }

    vec4 g1 = texelFetch(colortex1, src, 0);
    vec4 g2 = texelFetch(colortex2, src, 0);
    vec4 g3 = texelFetch(colortex3, src, 0);
    if (int(g3.a * 255.0 + 0.5) == ID_FRAME) {
        // The frame around the chosen block shines the same by day and night. On very bright ground it is dark instead.
        float around = 0.0, n = 0.0;
        for (int i = 0; i < 8; i++) {
            float a = TAU * float(i) / 8.0;
            ivec2 q = clamp(px + ivec2(vec2(cos(a), sin(a)) * screenSize().y * 0.012), ivec2(0), ivec2(screenSize()) - 1);
            if (int(texelFetch(colortex3, q, 0).a * 255.0 + 0.5) == ID_FRAME) continue;
            around += luminance(srgbToLinear(texelFetch(colortex1, q, 0).rgb)) * texelFetch(colortex2, q, 0).a; n += 1.0;
        }
        float glare = smoothstep(0.40, 0.46, around / max(n, 1.0)) * (1.0 - night) * float(HAS_SKY);
        vec3 c = SELECTION == 2 ? 0.55 + 0.45 * cos(TAU * (dot(playerPos + cameraPosition, vec3(0.21)) - frameTimeCounter * 0.2 + vec3(0.0, 0.33, 0.67))) : vec3(1.0, 0.98, 0.93) * (1.0 - glare);
        if (SELECTION == 0) c = vec3(0.0);
        colorOut = vec4(c * 0.85 / max(texelFetch(exposure_sampler, ivec2(0), 0).r, 0.05), 1.0);
        copyOut = colorOut;
        return;
    }
    vec3 albedo = srgbToLinear(g1.rgb);
    float ao = mix(1.0, g1.a, AMBIENT_OCCLUSION);
    vec3 N = decodeNormal(g2.rg);
    float lmBlock = g2.b, lmSky = g2.a;
    float smoothness = g3.r;
    float metal = step(0.9, g3.g);
    vec3 f0 = mix(vec3(g3.g), albedo, metal);
    float emission = g3.b;
    int id = int(g3.a * 255.0 + 0.5);
    bool hand = id == ID_HAND;
    vec3 worldPos = playerPos + cameraPosition;

#ifdef VOXY
    // Water of the far land: its waves calm down with distance, or they would flicker.
    bool lake = id == ID_WATER;
    if (lake && N.y > 0.5) N = normalize(mix(waveNormal(worldPos.xz, frameTimeCounter), vec3(0.0, 1.0, 0.0), 0.85 * smoothstep(120.0, 1200.0, dist)));
#endif

    // ---- Rain: darker, glossier surfaces and puddles with ripples ----
    float wetAmount = wetness * RAIN_PUDDLES;
    if (wetAmount > 0.001 && !hand && !isGlass(id) && id != ID_WATER) {
        float exposed = isEyeInWater == 1 ? 0.0 : smoothstep(0.82, 0.96, lmSky);
        float wet = wetAmount * exposed * smoothstep(-0.2, 0.5, N.y);
        float puddle = puddleMask(worldPos, N, lmSky) * min(wetAmount, 1.0) * float(isEyeInWater != 1);
        float porous = (1.0 - metal) * (id == ID_GLAZED || id == ID_OBSIDIAN || id == ID_GEM ? 0.2 : 1.0);
        albedo *= mix(1.0, 0.55, wet * porous * 0.8);
        smoothness = mix(smoothness, max(smoothness, 0.62), wet);
        smoothness = mix(smoothness, 0.97, puddle);
        f0 = mix(f0, vec3(0.02), puddle * (1.0 - metal));
        if (rainStrength > 0.01) N = normalize(mix(N, rainRipples(worldPos, frameTimeCounter), puddle * rainStrength * exp(-dist * 0.06)));
        else N = normalize(mix(N, vec3(0.0, 1.0, 0.0), puddle));
    }
    bool leaves = isLeaves(id);
    bool foliage = leaves || isPlant(id);
    // Inside a plant the sun is dimmed as well, not just the light of the sky.
    float selfShade = foliage ? mix(1.0, ao, 0.75) : mix(1.0, ao, 0.20);
    if (!hand) ao = pow(ao, 1.25);
#ifdef CONTACT_SHADE
    if (!hand && dist < 260.0 && AMBIENT_OCCLUSION > 0.0) {
        float c = contactShade(viewPos, mat3(gbufferModelView) * (isPlant(id) ? vec3(0.0, 1.0, 0.0) : N), dist, dither, foliage || dist > 90.0 ? 6 : 10);
        c = mix(1.0, saturate(c * 1.15), AMBIENT_OCCLUSION * smoothstep(260.0, 180.0, dist));
        ao *= c * c;
        selfShade *= mix(1.0, c, 0.45);
    }
#endif
    // Meadows and treetops are never one even green: broad patches, lighter and darker, warmer and cooler.
    if (id < ID_ENTITY && !hand && HAS_SKY && TEXTURE_DEPTH > 0.0) {
        float g = saturate((albedo.g - max(albedo.r, albedo.b)) / max(albedo.g, 0.01) * 3.0) * min(TEXTURE_DEPTH, 1.0);
        if (g > 0.004) {
        float a = valueNoise(worldPos.xz * 0.11) * 0.6 + valueNoise(worldPos.xz * 0.43 + worldPos.y * 0.3) * 0.4, b = valueNoise(worldPos.xz * 0.045 + 40.0);
        albedo *= mix(vec3(1.0), (0.72 + 0.56 * a) * mix(vec3(0.90, 1.0, 1.10), vec3(1.12, 1.0, 0.85), b), g);
        }
    }
    // Midday: grass and leaves turn a fresh, sunlit yellow-green, flowers burn brighter.
    float noon = hand ? 0.0 : summer() * smoothstep(0.2, 0.8, lmSky);
    if (noon > 0.001 && id < ID_ENTITY) {
        float hi = max(albedo.r, albedo.b), green = saturate((albedo.g - hi) / max(albedo.g, 0.01) * 3.0);
        albedo = mix(albedo, albedo.g * vec3(0.88, 1.38, 0.36), green * 0.72 * noon);
        if (id == ID_FLOWER || id == ID_TALL_FLOWER) albedo *= 1.0 + 0.35 * noon * (1.0 - green);
    }
    if (leaves && WOOD > 0.0) albedo = mix(albedo, luminance(albedo) * vec3(0.62, 1.22, 0.92), WOOD * 0.55);
    if (id == ID_BIRCH && WOOD > 0.0) albedo = mix(albedo, luminance(albedo) * vec3(0.55, 1.45, 1.10) + 0.004, WOOD);      // no red crowns in the blue forest
    if (JUNG > 0.0 && id < ID_ENTITY && !hand) {
        // Lush crowns, golden and deep green by turns; moss climbs the trunks.
        float a = valueNoise3(worldPos * 0.21 + 5.0) * 0.6 + valueNoise3(worldPos * 0.75) * 0.4;
        if (leaves || id == ID_COLUMN) albedo = mix(albedo, luminance(albedo) * mix(vec3(0.26, 1.28, 0.44), vec3(0.88, 1.42, 0.20), smoothstep(0.35, 0.65, a)), JUNG * 0.80);
        if (id == ID_JUNGLE_LOG && N.y > -0.5) {
            vec3 q = floor((worldPos - N * 0.01) * 16.0) / 16.0;
            float m = smoothstep(0.44, 0.60, valueNoise3(q * vec3(0.9, 0.35, 0.9)) * 0.60 + valueNoise3(q * 3.1 + 9.0) * 0.40 + 0.25 * max(N.y, 0.0));
            albedo = mix(albedo, (0.35 + hash13(q * 16.0)) * mix(vec3(0.030, 0.105, 0.030), vec3(0.110, 0.190, 0.022), a), m * JUNG * 0.92);
        }
    }
    if (id == ID_SNOW) albedo *= 0.80;
    if (id == ID_SAND && HAS_SKY) albedo *= mix(1.0, 0.40, night * smoothstep(0.1, 0.5, lmSky));      // dark, wet looking beaches at night
    // The air: in a cave neither the hour nor the weather changes it.
    float airSky = HAS_SKY ? smoothstep(0.0, 0.2, max(lmSky, float(eyeBrightnessSmooth.y) / 240.0)) : 1.0;
    float roughness = sq(1.0 - smoothness);
    float NoV = max(dot(N, V), 1e-3);

    // ---- Sun or moon ----
    vec3 direct = vec3(0.0), spec = vec3(0.0);
    float NoL = dot(N, lightDir);
    // Where no sky light arrives (the Nether, the End, deep caves) the sun cannot either: no need to look at its shadows.
    if ((NoL > 0.0 || foliage) && (lmSky > 0.0 || hand || isEyeInWater == 1)) {
        vec3 sh;
        if (hand) sh = vec3(smoothstep(0.85, 1.0, lmSky));
        else sh = shadowSoft(playerPos, foliage && NoL < 0.0 ? -N : N, lightDir, dither, foliage || dist > 90.0 ? 6 : 12);
        // Skylight 0 means a closed room: the shadow map cannot see that far, the light map can.
        bool below = isEyeInWater == 1 && worldPos.y < SEA_LEVEL && !hand;
        float openSky = float(eyeBrightnessSmooth.y) / 240.0;
        sh *= below ? max(smoothstep(0.0, 0.25, lmSky), 0.7 * smoothstep(0.0, 0.2, openSky)) : smoothstep(0.0, 0.25, lmSky);
        if (below) sh *= (0.45 + 1.9 * caustics(worldPos, lightDir, frameTimeCounter)) * waterTransmittance((SEA_LEVEL - worldPos.y) * 0.6);
        if (below && NIGHT_SEA == 1) sh *= mix(1.0, 0.45, night);
        if (below) lightColor = underwaterLight(lightColor);
        if (JUNG > 0.0 && !hand && !below)       // pools of light where the shafts end
            sh = max(sh, vec3(jungleShaft(worldPos, lightDir, frameTimeCounter) * 0.60 * JUNG * smoothstep(0.15, 0.55, lmSky)));
        if (HAS_SKY && !hand && maxOf(sh) > 0.0) sh *= cloudShadow(worldPos, lightDir, frameTimeCounter);
#if DAY_SKY == 1
        if (HAS_SKY && !hand && !below && night < 1.0) {
            float k = SKY_CAUSTICS * (1.0 - night) * (1.0 - rainStrength) * smoothstep(420.0, 140.0, dist);
            if (k > 0.0) sh *= mix(1.0, 0.48 + 1.8 * skyCaustics(worldPos, lightDir, frameTimeCounter, false), k);
            sh *= mix(1.0, lifeShadow(playerPos, lightDir), (1.0 - night) * (1.0 - 0.7 * rainStrength));
        }
#endif
        sh *= selfShade;
        direct = lightColor * sh * max(NoL, 0.0);
        if (foliage) direct += lightColor * sh * mix(vec3(0.45), vec3(0.85, 0.95, 0.40), noon) * (0.45 + 1.2 * pow(max(dot(-V, lightDir), 0.0), 5.0)) * max(-NoL, mix(0.25, 0.12, saturate(FOLIAGE_SHADE)));
        spec = specularBRDF(N, V, lightDir, max(roughness, 0.02), f0) * lightColor * sh * max(NoL, 0.0);
    }

    // ---- Sky, block light, the light in your hand ----
    // The crowns of the dark forest are dense, yet its floor is never black: moonlight seeps down between them.
    if (JUNG > 0.0 && !hand) ao = mix(ao, sqrt(ao) * 0.92 + 0.08, JUNG * 0.75);
    vec3 sky = skyIrradiance(N) * mix(mix(sq(lmSky), pow(lmSky, 1.2), JUNG), pow(lmSky, 0.8), WOOD) * ao;
    if (isEyeInWater == 1 && !hand) sky = max(sky, waterGlow(N, sunDir, cameraPosition.y, float(eyeBrightnessSmooth.y) / 240.0) * 1.6 * ao);
    vec3 lamps = blockLight(playerPos, N, lmBlock) * ao;
    float held = float(max(heldBlockLightValue, heldBlockLightValue2)) / 15.0;
    if (held > 0.0) lamps += vec3(1.0, 0.40, 0.13) * held * 2.6 / (1.0 + dist * dist * 0.35) * (0.4 + 0.6 * NoV);
    vec3 cave = vec3(0.0030, 0.0045, 0.0110) * ao * (1.0 + 6.0 * nightVision);
    if (!HAS_SKY) cave += skyIrradianceUp() * ao;

    vec3 kd = (1.0 - metal) * (1.0 - envBRDF(f0, NoV, 1.0 - smoothness));
    color = albedo * kd * (direct + sky + lamps + cave) * INV_PI + spec;

#ifdef VOXY
    if (lake) {
        // The same water as near by (program/translucent.fsh): turquoise over the shallows, ultramarine over the deep.
        float bed = textureLod(vxDepthTexOpaque, texcoord, 0.0).r;
        float th = bed <= 0.0 || bed >= 1.0 ? 30.0 : max(vxProj[3][2] / ((bed * 2.0 - 1.0) + vxProj[2][2]) + viewPos.z, 0.0);
        vec3 T = exp(-mix(vec3(0.62, 0.115, 0.075), vec3(0.80, 0.20, 0.09), night) * th);
        vec3 sunny = direct / max(max(NoL, 0.0), 0.05);
        vec3 deep = mix(mood(M_WATER_DEEP), mood(M_WATER_SHALLOW), exp(-th * 0.085)) * (0.25 + 0.75 * sq(lmSky)) * (0.65 + 0.35 * saturate(maxOf(sunny) / max(maxOf(lightColor), 1e-3)));
        float noonSea = summer();
        if (noonSea > 0.001) deep *= mix(1.0, 0.72 + 0.62 * valueNoise(worldPos.xz * vec2(0.035, 0.11) + frameTimeCounter * 0.05), noonSea);
        vec3 ground = vec3(0.46, 0.40, 0.27) * (direct + sky) * INV_PI;
        color = (ground * T + deep * (1.0 - T)) * (1.0 - fresnelDielectric(max(NoV, 0.02), 1.0 / 1.333)) + spec;
        if (noonSea > 0.001 && N.y > 0.5) color += sunSparks(worldPos.xz, playerPos, frameTimeCounter) * noonSea * WATER_GLITTER * 2.6 * smoothstep(1200.0, 300.0, dist) * sq(lmSky);
    }
#endif

    // ---- Fairy lights on snow, trees and grass ----
    if (night > 0.01 && FAIRY_LIGHTS > 0.0 && lmSky > 0.5 && HAS_SKY && !hand && dist < 260.0) {
        bool snow = id == ID_SNOW && N.y > 0.3;
        float dens = snow ? 0.60 : id == ID_SPRUCE ? 0.16 : leaves ? 0.030 : foliage ? 0.05 : 0.0;
        if (snow) dens *= 0.12 + 1.5 * smoothstep(0.42, 0.72, valueNoise(worldPos.xz * 0.09) * 0.7 + valueNoise(worldPos.xz * 0.37) * 0.3);
        if (id == ID_SPRUCE) dens *= step(0.45, valueNoise(floor(worldPos.xz / 9.0) + 3.0)) * 1.6 + 0.12;
        if (dens > 0.0) color += fairyLights(worldPos + N * 0.01, N, dist, min(dens * FAIRY_LIGHTS, 0.9), id == ID_SPRUCE, frameTimeCounter)
            * 3.4 * night * smoothstep(0.5, 0.9, lmSky) * (1.0 - rainStrength * 0.6);
    }

    // ---- Glow ----
    if (id == ID_LAVA && emission > 0.001) {
        // Lava shines by itself: no lamp light on top. Where the eye has grown used to the dark it must not burn out.
        color = lavaSurface(worldPos, N, dist, N.y > 0.5 ? shoreDistance(playerPos) : 10.0, frameTimeCounter)
              / pow(max(texelFetch(exposure_sampler, ivec2(0), 0).r, 1.0), 0.85);
    } else if (id == ID_END_PORTAL) color = endPortal(playerPos, worldPos, dir, N, frameTimeCounter);
    else if (isOre(id)) color += oreRadiance(id, albedo, emission);
    else if (emission > 0.001) color += emissiveRadiance(id, albedo * (IN_NETHER ? albedo + 0.12 : vec3(1.0)), emission) * (IN_NETHER ? 0.50 : 1.0);

    // ---- Life that shines in the dark ----
    if (WOOD > 0.0 && id < ID_ENTITY && !hand && id != ID_WATER && isEyeInWater == 0 && dist < 100.0) {
        float low = WOOD * DARK_FOREST * smoothstep(0.05, 0.35, lmSky), heart;
        vec3 core;
        vec3 warm = woodEmbers(worldPos, dist * 1.4 / (screenSize().y * gbufferProjection[1][1]) / max(NoV, 0.2), frameTimeCounter, core);
        // The embers lie on the ground: walls and leaves get none of the spark, only its light when they stand on that ground.
        bool ground = N.y > 0.5 && !foliage && id != ID_SHROOM_BLOCK;
        if (ground || foliage && !leaves) color += (albedo * warm + (ground ? core : vec3(0.0))) * low * smoothstep(100.0, 60.0, dist);
        if (ground && albedo.g > max(albedo.r, albedo.b) * 1.05) {
            vec4 fl = woodFlowers(worldPos - N * 0.01, dist, heart);
            color = mix(color, fl.rgb * (0.20 + 0.45 * heart) * mix(1.0, 0.7, night), fl.a * low);
        }
        if (foliage && !leaves && albedo.b > albedo.g * 1.5) color += vec3(0.10, 0.15, 1.00) * 0.34 * low * mix(1.0, 0.7, night);
    }
    float dark = HAS_SKY ? max(night, 1.0 - smoothstep(0.15, 0.65, lmSky)) : 1.0;
    if (LIVING_GLOW > 0.0 && isLiving(id)) {
        vec3 life = livingGlow(id, g1.rgb, worldPos, max(dark, WOOD * 0.6), frameTimeCounter);
        // Giant mushrooms keep their own colours in the forest: only the pale dots of the cap shine.
        if (WOOD > 0.0 && id == ID_SHROOM_BLOCK) {
            float hi = maxOf(g1.rgb), dots = smoothstep(0.30, 0.14, (hi - minOf(g1.rgb)) / max(hi, 0.02)) * smoothstep(0.55, 0.75, hi);
            life = mix(life, vec3(0.10, 0.62, 1.0) * dots * 0.55 * LIVING_GLOW, WOOD);
        } else if (WOOD > 0.0 && id != ID_FISH) life = mix(life, maxOf(life) * mix(vec3(0.10, 0.20, 1.0), vec3(0.08, 0.70, 1.0), valueNoise(worldPos.xz / 4.0 + 9.0)) * 0.7, WOOD * 0.85);
        color += life;
    }
    // Water dims the light of the sky, so what lies in full daylight is dry: no need to look for water above it.
    if (SEA_GLOW > 0.0 && dist < 72.0 && (lmSky < 0.97 || isEyeInWater == 1) && !IN_NETHER && !hand && id < ID_ENTITY && !isPlant(id) && !isGlass(id) && !isEmitter(id)) {
        ivec3 vc = ivec3(floor(playerToVoxel(playerPos + N * 0.5)));
        // Only the surface of water has faces, so its inside is empty here: look upwards for the surface.
        bool wet = isEyeInWater == 1 && worldPos.y < SEA_LEVEL;
        for (int i = 0; i < 24 && !wet; i++) {
            uint nb = readVoxel(vc + ivec3(0, i, 0));
            if (voxelId(nb) == ID_WATER) wet = true;
            else if (voxelSolid(nb)) break;
        }
        if (wet) {
            // The true face of the block: N is tilted by the relief of the texture, which repeats on every block.
            vec3 an = abs(N), face = an.y >= max(an.x, an.z) ? vec3(0.0, sign(N.y), 0.0) : an.x > an.z ? vec3(sign(N.x), 0.0, 0.0) : vec3(0.0, 0.0, sign(N.z));
            an = abs(face);
            vec3 ax = an.y > 0.6 ? vec3(1.0, 0.0, 0.0) : an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), ay = an.y > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
            float plane = floor(dot(worldPos, face) * 2.0 + 0.5);
            vec3 a = anemones(worldPos, playerPos, ax, ay, face, V, dist, mod(plane, 61.0), dither, frameTimeCounter);
            color += a * SEA_GLOW * mix(0.12, 1.0, dark) * smoothstep(72.0, 40.0, dist) * 1.5;
        }
    }

    // ---- Reflections ----
#if REFLECTIONS == 1
    if (smoothness > 0.32 && !hand) {
        vec3 R;
        if (roughness < 0.015) R = reflect(-V, N);
        else {
            mat3 tbn = tbnFrom(N);
            vec3 Ve = V * tbn;
            vec2 u = fract(r2(frameCounter % 256) + vec2(dither, ign(gl_FragCoord.yx + 17.0, frameCounter)));
            vec3 H = tbn * sampleGGXVNDF(Ve, min(roughness, 0.06), u);
            R = reflect(-V, H);
            if (dot(R, N) <= 0.0) R = reflect(-V, N);
        }
#ifdef VOXY
        if (lake) R = normalize(vec3(R.x, max(abs(R.y), 0.01), R.z));
#endif
        vec3 env = vec3(0.0);
        float found = 0.0;
        vec3 viewR = mat3(gbufferModelView) * R;
        vec3 viewN = mat3(gbufferModelView) * N;
        // Leaves and grass only have a faint sheen: the sky is enough for that. Tracing a ray for every leaf halved the frame rate in forests.
        bool faint = foliage || smoothness < 0.40;
        vec3 ss = vec3(0.0);
#ifdef VOXY
        // What Voxy's land mirrors lies farther away still, where only the direction counts.
        if (depth >= 1.0) { if (!faint) ss = traceFar(depthtex0, viewPos, viewR, 220.0); }
        else
#endif
        if (!faint) ss = traceScreen(depthtex0, viewPos + viewN * (0.01 + dist * 0.002), viewR, dither, REFLECTION_STEPS);
        if (ss.z > 0.5) {
            float hd = texture(depthtex0, ss.xy).r;
            vec3 hitPlayer = viewToPlayer(sceneToView(ss.xy, hd));
            vec2 prev = reproject(hitPlayer);
            if (all(greaterThan(prev, vec2(0.0))) && all(lessThan(prev, vec2(1.0)))) {
                env = texture(colortex6, prev).rgb;
                found = screenEdgeFade(ss.xy) * screenEdgeFade(prev);
            }
        }
        if (found < 0.999) {
            vec3 fallback;
            float t; vec3 hn; uint vox;
            bool hit = false;
#ifdef VOXEL_REFLECTIONS
            if (!faint) hit = traceVoxels(playerPos + N * 0.03, R, 96.0, t, hn, vox);
#endif
            if (hit) {
                vec3 hp = playerPos + N * 0.03 + R * t;
                fallback = shadeVoxelHit(hp, hn, vox, lightDir, lightColor, sq(lmSky));
                float fd = fogDensityFar(cameraPosition.y, rainStrength, night) * airSky;
                float ft = exp(-fd * t);
                fallback = fallback * ft + skyAverage() * (1.0 - ft) * 0.6;
            } else {
                fallback = skyPanorama(R) * smoothstep(0.3, 0.9, lmSky);
            }
            env = mix(fallback, env, found);
        }
        // A rougher surface gathers light from a wider cone: blend towards the light arriving from all around.
        vec3 wide = (skyIrradiance(R) * sq(lmSky) * ao + lamps) * INV_PI;
        env = mix(env, wide, saturate(roughness * 5.0) * 0.65 * metal);
        color += env * envBRDF(f0, NoV, 1.0 - smoothness) * smoothstep(0.32, 0.6, smoothness);
    }
#endif

    // ---- Water and air between the camera and the surface ----
    if (isEyeInWater == 1) {
        // The water in between is added in composite, when its surface has been drawn too.
    } else if (isEyeInWater == 2) {
        color = mix(color, vec3(1.2, 0.3, 0.05), 1.0 - exp(-dist * 1.2));
    } else if (!hand) {
        vec4 fog, clouds;
        airAt(texcoord, -viewPos.z, false, fog, clouds);
        // Far land takes on the colours of the sky behind it, first in the shadows: aerial perspective like in a painting.
        if (dist > FOG_RANGE * 0.5) {
            float fd = fogDensityFar(cameraPosition.y, rainStrength, night) * airSky;
            float ft = exp(-fd * 1.6 * (dist - FOG_RANGE * 0.5));
            vec3 air = HAS_SKY ? skyGradient(normalize(vec3(dir.x, max(dir.y, 0.04), dir.z)), sunDir) : skyAverage();
            color = color * ft + mix(air, skyAverage(), 0.35) * (1.0 - ft) * 0.9;
        }
#ifdef VOXY
        // Where even Voxy's land ends it melts into the sky.
        float rim = float(vxRenderDistance) * 16.0;
        if (HAS_SKY && dist > rim * 0.7) color = mix(color, skyGradient(normalize(vec3(dir.x, max(dir.y, 0.04), dir.z)), sunDir), smoothstep(rim * 0.70, rim * 0.98, dist));
#endif
        if (dist > 60.0) color = color * clouds.a + clouds.rgb;
        color = color * fog.a + fog.rgb;
    }
    color *= 1.0 - blindness;

    colorOut = vec4(max(color, 0.0), 1.0);
    copyOut = vec4(colorOut.rgb, id >= ID_ENTITY && id != ID_FISH ? 0.0 : 1.0);      // alpha 0: a boat or who sits in it, for the water
}
