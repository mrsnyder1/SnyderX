// SnyderX - shading: block light from the voxel light volume, BRDF, wet streets.
#ifndef LIGHTING_GLSL
#define LIGHTING_GLSL

#include "/lib/common.glsl"
#include "/lib/voxel.glsl"
#include "/lib/materials.glsl"

uniform sampler3D light_sampler_a;
const float LIGHT_GAIN = 3.2;
const float LAMP_REACH = 10.0;

// Coloured block light at a player space point, and how much of it comes from the volume (0 outside).
vec3 volumeLight(vec3 playerPos, out float inside) {
    vec3 v = playerToVoxel(playerPos);
    inside = inVolume(v) ? volumeEdgeFade(v) : 0.0;
    if (inside <= 0.0) return vec3(0.0);
#ifdef COLORED_LIGHT
    // Warm pools with soft borders: the faint far tail of each lamp is dropped, so the blue around them stays pure.
    vec3 L = texture(light_sampler_a, v / vec3(VOXEL_DIM)).rgb * LIGHT_GAIN;
    float m = maxOf(L);
    return L * (m / (m + 0.35)) * inside;
#else
    return vec3(0.0);
#endif
}

// Distance to the shore in blocks for a point on a water surface (10 = far away or unknown): see lib/floodfill.glsl.
float shoreDistance(vec3 playerPos) {
    vec3 v = playerToVoxel(playerPos);
    v.y = floor(v.y - 0.02) + 0.5;
    if (!inVolume(v)) return 10.0;
    float a = texture(light_sampler_a, v / vec3(VOXEL_DIM)).a;
    return mix(10.0, (1.0 - a) * 10.0, volumeEdgeFade(v));
}

// Torch light from the vanilla light map, for what lies outside the volume.
vec3 vanillaBlockLight(float lm) {
    return (IN_NETHER ? vec3(0.42, 0.055, 0.010) : vec3(1.0, 0.36, 0.10)) * (pow(lm, 4.0) * 2.0 + pow(lm, 1.5) * 0.05) * BLOCKLIGHT_STRENGTH;
}

vec3 blockLight(vec3 playerPos, vec3 normal, float lmBlock) {
    float inside;
    vec3 L = volumeLight(playerPos + normal * 0.55, inside);
#ifndef COLORED_LIGHT
    inside = 0.0;
#endif
    // The volume gives bright pools, but they end after a few blocks. The game's own light level reaches as far as
    // players expect of a torch: it carries the light on, in the colour of whatever lamp is near.
    if (inside > 0.0 && lmBlock > 0.0 && !IN_NETHER) {
        float m = maxOf(L);
        vec3 hue = mix(vec3(1.0, 0.42, 0.14), L / max(m, 1e-6), smoothstep(0.0, 1e-3, m));
        hue = pow(max(hue, vec3(0.0)), vec3(0.62));       // paler and more golden than the pool itself
        L += hue * LAMP_REACH * lmBlock / (4.0 - 3.0 * lmBlock) * BLOCKLIGHT_STRENGTH * inside;
    }
    return L + vanillaBlockLight(lmBlock) * (1.0 - inside);
}

// ---- BRDF ----
vec3 fresnelSchlick(float cosT, vec3 f0) { return f0 + (1.0 - f0) * pow5(1.0 - cosT); }
float fresnelDielectric(float cosI, float eta) {
    float sinT2 = eta * eta * (1.0 - cosI * cosI);
    if (sinT2 >= 1.0) return 1.0;
    float cosT = sqrt(1.0 - sinT2);
    float rs = (eta * cosI - cosT) / (eta * cosI + cosT);
    float rp = (eta * cosT - cosI) / (eta * cosT + cosI);
    return 0.5 * (rs * rs + rp * rp);
}
float ggxD(float NoH, float a) { float a2 = a * a; float d = NoH * NoH * (a2 - 1.0) + 1.0; return a2 / (PI * d * d); }
float smithG(float NoV, float NoL, float a) {
    float k = a * 0.5;
    return NoL / (NoL * (1.0 - k) + k) * NoV / (NoV * (1.0 - k) + k);
}
// Specular reflectance for a light of unit irradiance (already multiplied by NoL). alpha = (1 - smoothness)^2.
vec3 specularBRDF(vec3 N, vec3 V, vec3 L, float alpha, vec3 f0) {
    vec3 H = normalize(V + L);
    float NoL = max(dot(N, L), 0.0), NoV = max(dot(N, V), 1e-3), NoH = max(dot(N, H), 0.0), VoH = max(dot(V, H), 0.0);
    float a = max(alpha, 0.002);
    return ggxD(NoH, a) * smithG(NoV, NoL, a) / (4.0 * NoV) * fresnelSchlick(VoH, f0);
}
// Split sum approximation of the environment BRDF (Karis). Takes the perceptual roughness, 1 - smoothness.
vec3 envBRDF(vec3 f0, float NoV, float roughness) {
    const vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022), c1 = vec4(1.0, 0.0425, 1.04, -0.04);
    vec4 r = roughness * c0 + c1;
    float a004 = min(r.x * r.x, exp2(-9.28 * NoV)) * r.x + r.y;
    vec2 ab = vec2(-1.04, 1.04) * a004 + r.zw;
    return f0 * ab.x + ab.y;
}

// GGX visible normal sample (Heitz) in tangent space around +Z.
vec3 sampleGGXVNDF(vec3 Ve, float a, vec2 u) {
    vec3 Vh = normalize(vec3(a * Ve.x, a * Ve.y, Ve.z));
    float lensq = Vh.x * Vh.x + Vh.y * Vh.y;
    vec3 T1 = lensq > 0.0 ? vec3(-Vh.y, Vh.x, 0.0) / sqrt(lensq) : vec3(1.0, 0.0, 0.0);
    vec3 T2 = cross(Vh, T1);
    float r = sqrt(u.x), phi = TAU * u.y;
    float t1 = r * cos(phi), t2 = r * sin(phi);
    float s = 0.5 * (1.0 + Vh.z);
    t2 = (1.0 - s) * sqrt(1.0 - t1 * t1) + s * t2;
    vec3 Nh = t1 * T1 + t2 * T2 + sqrt(max(0.0, 1.0 - t1 * t1 - t2 * t2)) * Vh;
    return normalize(vec3(a * Nh.x, a * Nh.y, max(0.0, Nh.z)));
}

// ---- Rain ----
// Puddles collect where the sky reaches flat ground; everything else just gets darker and glossier.
float puddleMask(vec3 worldPos, vec3 normal, float skyLm) {
    float level = smoothstep(0.75, 0.97, normal.y);
    float sky = smoothstep(0.82, 0.96, skyLm);
    float n = fbm(worldPos.xz * 0.11, 3) * 0.8 + valueNoise(worldPos.xz * 0.9) * 0.2;
    return level * sky * smoothstep(0.40, 0.56, n);
}
vec3 rainRipples(vec3 worldPos, float time) {
    vec2 sum = vec2(0.0);
    for (int i = 0; i < 3; i++) {
        vec2 p = worldPos.xz * 3.2 + vec2(float(i) * 7.1, float(i) * 3.3);
        vec2 cell = floor(p), f = fract(p) - 0.5;
        float h = hash12(cell + float(i) * 13.0);
        float t = fract(time * 1.3 + h);
        vec2 off = (hash22(cell) - 0.5) * 0.5;
        float d = length(f - off);
        float ring = sin((d - t * 0.5) * 34.0) * exp(-d * 7.0) * (1.0 - t) * smoothstep(0.0, 0.05, t);
        sum += normalize(f - off + 1e-4) * ring;
    }
    return vec3(sum.x * 0.12, 1.0, sum.y * 0.12);
}

#endif
