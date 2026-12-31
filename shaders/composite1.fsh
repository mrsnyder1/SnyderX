#version 430 compatibility
// SnyderX - temporal anti-aliasing: blends each frame with the last one, reprojected, clipped to the colours around it.
// Also smooths the noise of the soft shadows, fog and rough reflections. Out: colortex6 (history and result).
#include "/lib/common.glsl"
#include "/lib/space.glsl"

in vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D colortex6;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex3;
uniform vec3 relativeEyePosition;      // from the head of the player to the camera

/* RENDERTARGETS: 6 */
layout(location = 0) out vec4 outHistory;

vec3 toYCoCg(vec3 c) { return vec3(0.25 * c.r + 0.5 * c.g + 0.25 * c.b, 0.5 * c.r - 0.5 * c.b, -0.25 * c.r + 0.5 * c.g - 0.25 * c.b); }
vec3 fromYCoCg(vec3 c) { return vec3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z); }
// Compress highlights so a bright lamp does not dominate the neighbourhood statistics.
vec3 squash(vec3 c) { return c / (1.0 + luminance(c)); }
vec3 unsquash(vec3 c) { return c / max(1.0 - luminance(c), 1e-3); }

// Catmull-Rom history fetch with 5 bilinear taps (sharper than plain bilinear).
vec3 sampleHistory(vec2 uv) {
    vec2 size = screenSize();
    vec2 p = uv * size - 0.5, f = fract(p), tc = floor(p) + 0.5;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f);
    vec2 w12 = w1 + w2, tc0 = (tc - 1.0) / size, tc3 = (tc + 2.0) / size, tc12 = (tc + w2 / w12) / size;
    vec3 c = texture(colortex6, vec2(tc12.x, tc0.y)).rgb * (w12.x * w0.y)
           + texture(colortex6, vec2(tc0.x, tc12.y)).rgb * (w0.x * w12.y)
           + texture(colortex6, tc12).rgb * (w12.x * w12.y)
           + texture(colortex6, vec2(tc3.x, tc12.y)).rgb * (w3.x * w12.y)
           + texture(colortex6, vec2(tc12.x, tc3.y)).rgb * (w12.x * w3.y);
    float wsum = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
    return max(c / wsum, 0.0);
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec3 current = texelFetch(colortex0, px, 0).rgb;
    if (any(isnan(current)) || any(isinf(current))) current = vec3(0.0);
#ifndef TAA
    outHistory = vec4(current, 1.0);
    return;
#else
    // Neighbourhood statistics, and the closest depth around (keeps edges of near objects stable).
    vec3 m1 = vec3(0.0), m2 = vec3(0.0);
    float closest = 1.0;
    ivec2 closestPx = px;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        ivec2 q = clamp(px + ivec2(x, y), ivec2(0), ivec2(screenSize()) - 1);
        vec3 c = toYCoCg(squash(texelFetch(colortex0, q, 0).rgb));
        m1 += c; m2 += c * c;
        float d = texelFetch(depthtex0, q, 0).r;
        if (d < closest) { closest = d; closestPx = q; }
    }
    m1 /= 9.0; m2 /= 9.0;
    vec3 sigma = sqrt(max(m2 - m1 * m1, 0.0));

    vec2 prevUv;
    if (closest < 0.56) prevUv = texcoord;   // the hand moves with the camera
    else {
        vec2 uv = (vec2(closestPx) + 0.5) / screenSize();
        if (isSky(uv, closest)) {
            // Sky: only the camera's rotation matters.
            vec4 v = gbufferProjectionInverse * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
            vec3 d = mat3(gbufferModelViewInverse) * normalize(v.xyz / v.w);
            vec4 c = gbufferPreviousProjection * vec4(mat3(gbufferPreviousModelView) * d, 1.0);
            prevUv = texcoord + (c.xy / c.w * 0.5 + 0.5 - uv);
        } else {
            vec3 p = viewToPlayer(sceneToView(uv, closest));
            if (int(texelFetch(colortex3, closestPx, 0).a * 255.0 + 0.5) == ID_SELF && texelFetch(depthtex1, closestPx, 0).r == closest) {
                // Your own body in third person travels with the camera, which circles around its head.
                vec3 q = p + relativeEyePosition - transpose(mat3(gbufferPreviousModelView)) * vec3(0.0, 0.0, length(relativeEyePosition));
                vec4 c = gbufferPreviousProjection * vec4(mat3(gbufferPreviousModelView) * q + gbufferPreviousModelView[3].xyz, 1.0);
                prevUv = texcoord + (c.xy / c.w * 0.5 + 0.5 - uv);
            } else prevUv = texcoord + (reproject(p) - uv);
        }
    }
    bool offscreen = any(lessThan(prevUv, vec2(0.0))) || any(greaterThan(prevUv, vec2(1.0)));
    vec3 history = offscreen ? current : sampleHistory(prevUv);

    if (any(isnan(history)) || any(isinf(history))) history = current;
    // Clip the history towards the centre of the neighbourhood box (variance clipping).
    vec3 h = toYCoCg(squash(history));
    vec3 lo = m1 - sigma * 1.25, hi = m1 + sigma * 1.25;
    vec3 center = 0.5 * (lo + hi), ext = 0.5 * (hi - lo) + 1e-5;
    vec3 off = h - center;
    vec3 unit = abs(off / ext);
    float maxUnit = max(unit.x, max(unit.y, unit.z));
    if (maxUnit > 1.0) h = center + off / maxUnit;
    history = unsquash(fromYCoCg(h));

    vec2 velocityPx = (texcoord - prevUv) * screenSize();
    float blend = mix(0.92, 0.80, saturate(length(velocityPx) / 12.0));
    if (offscreen) blend = 0.0;
    vec3 result = mix(current, history, blend);
    outHistory = vec4(max(result, 0.0), 1.0);
#endif
}
