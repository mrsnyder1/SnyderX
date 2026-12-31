#version 430 compatibility
// SnyderX - clouds at half resolution (scale.deferred1 = 0.5), averaged over many frames.
// Out: colortex8 = colour and transmittance, colortex9 = distance of the clouds.
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/clouds.glsl"

in vec2 texcoord;
uniform sampler2D depthtex0;
uniform sampler2D colortex8;
uniform sampler2D colortex9;
uniform vec3 sunPosition;
uniform float frameTimeCounter;
uniform int frameCounter;

/* RENDERTARGETS: 8,9 */
layout(location = 0) out vec4 cloudOut;
layout(location = 1) out vec4 distOut;

void main() {
    cloudOut = vec4(0.0, 0.0, 0.0, 1.0); distOut = vec4(CLOUD_FAR, 0.0, 0.0, 1.0);
    if (!HAS_SKY) return;
    float depth = texture(depthtex0, texcoord).r;
    vec3 playerPos = viewToPlayer(sceneToView(texcoord, depth));
    bool open = isSky(texcoord, depth);
#ifdef VOXY
    if (!open) seaHold = float(vxRenderDistance) * 16.0 * 0.80;                   // do not hide the far land
#endif
    float tMax = open ? 1e6 : length(playerPos);
    if (tMax < 60.0) return;
    vec3 dir = normalize(playerPos);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float dither = ign(gl_FragCoord.xy, frameCounter);
    vec2 halfSize = floor(screenSize() * 0.5);
    // Clouds change slowly: each frame draws a quarter of the sky in 16x16 blocks and carries the rest over.
    int tile = ((int(gl_FragCoord.x) >> 4) & 1) | (((int(gl_FragCoord.y) >> 4) & 1) << 1);
    if (open && frameCounter > 8 && tile != (frameCounter & 3)) {
        float d0 = texture(colortex9, clamp(texcoord * halfSize, vec2(0.75), halfSize - 0.75) / screenSize()).r;
        vec2 from = reproject(dir * d0);
        if (all(greaterThan(from, vec2(0.004))) && all(lessThan(from, vec2(0.996)))) {
            vec2 at = clamp(from * halfSize, vec2(0.75), halfSize - 0.75) / screenSize();
            vec4 old = texture(colortex8, at);
            vec2 oldDist = texture(colortex9, at).rg;
            // Not where land covered the clouds a moment ago.
            if (abs(oldDist.g - old.a) < 0.01 && !any(isnan(old)) && !any(isinf(old))) {
                cloudOut = old; distOut = vec4(oldDist.r, old.a, 0.0, 1.0);
                return;
            }
        }
    }
    float dist;
    vec4 cur = renderClouds(cameraPosition, dir, tMax, sunDir, frameTimeCounter, dither, CLOUD_STEPS, false, dist);
    cloudOut = cur; distOut = vec4(dist, open ? cur.a : 0.0, 0.0, 1.0);

    // Where was this piece of cloud a frame ago?
    vec2 prev = reproject(dir * min(dist, tMax));
    if (any(lessThan(prev, vec2(0.002))) || any(greaterThan(prev, vec2(0.998))) || frameCounter < 3) return;
    vec2 halfRes = floor(screenSize() * 0.5);
    vec2 q = clamp(prev * halfRes, vec2(0.75), halfRes - 0.75) / screenSize();
    vec4 hist = texture(colortex8, q);
    float histDist = texture(colortex9, q).r;
    if (any(isnan(hist)) || any(isinf(hist))) return;
    float keep = 0.93;
    if (!open) keep = abs(histDist - dist) < 0.35 * dist ? 0.85 : 0.0;
    // A big change means something uncovered the sky: trust the new sample more.
    keep *= 1.0 - 0.75 * smoothstep(0.55, 0.95, abs(hist.a - cur.a));
    // Moving fast blurs less if history counts less.
    keep *= mix(1.0, 0.90, saturate(length((prev - texcoord) * screenSize()) / 30.0));
    cloudOut = mix(cur, hist, keep);
    distOut = vec4(mix(dist, histDist, keep * 0.9), open ? cloudOut.a : 0.0, 0.0, 1.0);
}
