// SnyderX - sun and moon shadows: a distorted shadow map with soft, contact hardening penumbras and coloured light
// through stained glass and water.
#ifndef SHADOWS_GLSL
#define SHADOWS_GLSL

#include "/lib/common.glsl"
#include "/lib/shadowconst.glsl"

const int shadowMapResolution = 4096;   // [2048 3072 4096 6144 8192]
const float shadowDistance = 128.0;
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 2.0;
const float SHADOW_DISTORT = 0.86;

vec2 distortShadow(vec2 p) { return p / (length(p) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT)); }
float distortFactor(vec2 p) { return length(p) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT); }

#ifndef SHADOW_PASS
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;

// Shadow screen position of a player space point (xy distorted), plus the size of a shadow texel in blocks there.
vec3 shadowScreen(vec3 playerPos, out float texelBlocks) {
    vec4 p = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    float f = distortFactor(p.xy);
    texelBlocks = 2.0 * shadowDistance / float(shadowMapResolution) * f;
    p.xy /= f;
    return p.xyz * 0.5 + 0.5;
}

bool insideShadow(vec3 s) { return all(greaterThan(s.xy, vec2(0.002))) && all(lessThan(s.xy, vec2(0.998))) && s.z < 1.0; }

// Depth test of the four nearest shadow texels, blended bilinearly: smooth edges like hardware filtering.
float pcfGather(sampler2D tex, vec3 s) {
    vec2 size = vec2(float(shadowMapResolution));
    vec2 p = s.xy * size - 0.5;
    vec2 f = fract(p);
    vec4 d = textureGather(tex, (floor(p) + 1.0) / size, 0);
    vec4 lit = step(vec4(s.z), d);
    return mix(mix(lit.w, lit.z, f.x), mix(lit.x, lit.y, f.x), f.y);
}

// One filtered lookup, coloured by stained glass and water in the way.
vec3 shadowTap(vec3 s) {
    float total = pcfGather(shadowtex0, s);
    if (total > 0.999) return vec3(1.0);       // nothing at all in the way
    float opaque = pcfGather(shadowtex1, s);
    if (opaque < 0.001) return vec3(0.0);
    vec3 tint = texture(shadowcolor0, s.xy).rgb;
    return total + (opaque - total) * tint;
}

// Cheap shadow for the fog: one tap.
vec3 shadowSimple(vec3 playerPos) {
    float tb;
    vec3 s = shadowScreen(playerPos, tb);
    if (!insideShadow(s)) return vec3(1.0);
    s.z -= 0.0002;
    return shadowTap(s);
}

// Soft shadow for a surface. normal in player space, lightDir towards the sun or moon.
// taps: 12, or 6 where the surface is so uneven or so far away that nobody could tell.
vec3 shadowSoft(vec3 playerPos, vec3 normal, vec3 lightDir, float dither, int taps) {
    float NoL = dot(normal, lightDir);
    float tb;
    vec4 c = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    float f = distortFactor(c.xy);
    tb = 2.0 * shadowDistance / float(shadowMapResolution) * f;
    // Normal offset bias, larger where texels are larger and the light grazes.
    vec3 biased = playerPos + normal * tb * (0.6 + 1.6 * (1.0 - abs(NoL))) + lightDir * tb * 0.25;
    float tb2;
    vec3 s = shadowScreen(biased, tb2);
    if (!insideShadow(s)) return vec3(1.0);
    float depthToBlocks = 2.0 / abs(shadowProjection[2][2]);

    // Blocker search: how far is the occluder? Far occluders give soft edges, near ones sharp.
    float rot = dither * TAU;
    mat2 R = mat2(cos(rot), sin(rot), -sin(rot), cos(rot));
    float searchBlocks = 0.4 + 0.6 * SHADOW_SOFTNESS;
    float searchUv = searchBlocks / (2.0 * shadowDistance) / f;
    float blockers = 0.0, nb = 0.0;
    for (int i = 0; i < 6; i++) {
        float a = (float(i) + 0.5) / 6.0;
        vec2 o = R * vec2(cos(a * 12.566), sin(a * 12.566)) * sqrt(a) * searchUv;
        float d = texture(shadowtex0, s.xy + o).r;
        if (d < s.z - 0.00005) { blockers += s.z - d; nb += 1.0; }
    }
    if (nb < 0.5) return vec3(1.0);
    float blockerBlocks = blockers / nb * depthToBlocks;
    float penumbra = clamp(blockerBlocks * 0.018 * SHADOW_SOFTNESS, tb * 1.2, 1.5);
    float radiusUv = penumbra / (2.0 * shadowDistance) / f;

    vec3 sum = vec3(0.0);
    for (int k = 0; k < taps; k++) {
        // Four samples spread over the whole disc first: if they agree, this is no edge and the rest would say the same.
        if (k == 4 && nb > 4.5 && maxOf(sum) < 0.002) return vec3(0.0);
        if (k == 4 && minOf(sum) > 3.998) return vec3(1.0);
        int i = (k * 5) % 12;
        float a = (float(i) + 0.5) / 12.0;
        vec2 o = R * vec2(cos(a * 30.0), sin(a * 30.0)) * sqrt(a) * radiusUv;
        sum += shadowTap(vec3(s.xy + o, s.z - 0.00004));
    }
    return sum / float(taps);
}
#endif

#endif
