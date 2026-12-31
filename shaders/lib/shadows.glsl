// SnyderX - sun and moon shadows: a distorted shadow map with soft, contact hardening penumbras and coloured light
// through stained glass and water.
#ifndef SHADOWS_GLSL
#define SHADOWS_GLSL

#include "/lib/common.glsl"
#include "/lib/shadowconst.glsl"

const int shadowMapResolution = 2048;   // [1024 2048 3072 4096 6144 8192]
const float shadowDistance = 128.0;
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 2.0;
const float SHADOW_DISTORT = 0.86;

vec2 distortShadow(vec2 p) { return p / (length(p) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT)); }
float distortFactor(vec2 p) { return length(p) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT); }

#ifndef SHADOW_PASS
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform sampler2DShadow shadowtex0;
uniform sampler2DShadow shadowtex1;
uniform sampler2D shadowcolor0;

vec3 shadowScreen(vec3 playerPos, out float texelBlocks) {
    vec4 p = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    float f = distortFactor(p.xy);
    texelBlocks = 2.0 * shadowDistance / float(shadowMapResolution) * f;
    p.xy /= f;
    return p.xyz * 0.5 + 0.5;
}

bool insideShadow(vec3 s) { return all(greaterThan(s.xy, vec2(0.002))) && all(lessThan(s.xy, vec2(0.998))) && s.z < 1.0; }

// Hardware 2x2 PCF lookup, coloured by stained glass and water only when translucent occluders exist.
vec3 shadowTap(vec3 s) {
    float total = texture(shadowtex0, s);
    if (total > 0.999) return vec3(1.0);
    float opaque = texture(shadowtex1, s);
    if (opaque < 0.001) return vec3(0.0);
    vec3 tint = texture(shadowcolor0, s.xy).rgb;
    return total + (opaque - total) * tint;
}

vec3 shadowSimple(vec3 playerPos) {
    float tb;
    vec3 s = shadowScreen(playerPos, tb);
    if (!insideShadow(s)) return vec3(1.0);
    s.z -= 0.00025;
    return shadowTap(s);
}

// Fast hardware-PCF soft shadows: 4 rotated Vogel taps (= 16 texel comparisons) with 2-tap early-out.
vec3 shadowSoft(vec3 playerPos, vec3 normal, vec3 lightDir, float dither) {
    float NoL = dot(normal, lightDir);
    vec4 c = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    float f = distortFactor(c.xy);
    float tb = 2.0 * shadowDistance / float(shadowMapResolution) * f;
    float dist = length(playerPos);
    // Floor bias so 4096/6144 maps and distant depth-buffer precision never cause shadow acne flicker.
    float biasScale = max(tb, 0.055) + dist * 0.0008;
    vec3 biased = playerPos + normal * biasScale * (0.85 + 1.8 * (1.0 - abs(NoL))) + lightDir * biasScale * 0.35;
    float tb2;
    vec3 s = shadowScreen(biased, tb2);
    if (!insideShadow(s)) return vec3(1.0);
    s.z -= 0.00022 + dist * 0.000002;

    float radiusUv = (max(tb, 0.045) * (1.1 + 1.8 * SHADOW_SOFTNESS)) / (2.0 * shadowDistance) / f;
    float rot = dither * TAU;
    float cs = cos(rot), sn = sin(rot);
    mat2 R = mat2(cs, sn, -sn, cs);

    const vec2 DISC[4] = vec2[4](
        vec2( 0.3536,  0.3536),
        vec2(-0.5620,  0.4680),
        vec2(-0.2240, -0.8420),
        vec2( 0.8910, -0.3480)
    );
    vec3 sum = shadowTap(vec3(s.xy + R * DISC[0] * radiusUv, s.z))
             + shadowTap(vec3(s.xy + R * DISC[1] * radiusUv, s.z));
    vec3 res;
    if (maxOf(sum) < 0.002) res = vec3(0.0);
    else if (min(sum.r, min(sum.g, sum.b)) > 1.998) res = vec3(1.0);
    else {
        sum += shadowTap(vec3(s.xy + R * DISC[2] * radiusUv, s.z))
             + shadowTap(vec3(s.xy + R * DISC[3] * radiusUv, s.z));
        res = sum * 0.25;
    }
    float edge = smoothstep(0.002, 0.045, min(min(s.x, 1.0 - s.x), min(s.y, 1.0 - s.y)));
    return mix(vec3(1.0), res, edge);
}
#endif

#endif
