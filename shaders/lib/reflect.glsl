// SnyderX - reflections: screen space tracing first, the voxel world for what the screen does not show, then the sky.
#ifndef REFLECT_GLSL
#define REFLECT_GLSL

#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"

uniform float near;

#ifdef VOXY
// Far mountains mirrored in water: so far away, only the direction of the ray counts.
vec3 traceFar(sampler2D depthTex, vec3 viewPos, vec3 viewDir, float len) {
    if (viewDir.z >= -0.02) return vec3(0.0);
    vec2 q = viewToScreen(viewPos + viewDir * 4000.0).xy;
    if (any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) return vec3(0.0);
    float d = texture(depthTex, q).r;
    if (isSky(q, d) || sceneLinear(q, d) <= max(len, -viewPos.z * 1.6)) return vec3(0.0);
    // Only what stands above the mirror can show in it, never the far end of the same sea.
    if (viewToPlayer(sceneToView(q, d)).y < viewToPlayer(viewPos).y + 3.0) return vec3(0.0);
    return vec3(q, 1.0);
}
#endif

// Screen space ray march. Returns the hit uv in xy and 1 in z on a hit.
vec3 traceScreen(sampler2D depthTex, vec3 viewPos, vec3 viewDir, float dither, int steps) {
    float len = 220.0;
    if (viewDir.z > 0.0) len = min(len, (-near * 1.5 - viewPos.z) / viewDir.z);
    if (len <= 0.05) return vec3(0.0);
#ifdef VOXY
    // The normal depth buffer ends at the far plane: a ray that starts out there finds nothing in it, only false hits.
    if (viewToScreen(viewPos + viewDir * len).z >= 1.0) return traceFar(depthTex, viewPos, viewDir, len);
#endif
    vec3 a = viewToScreen(viewPos);
    vec3 b = viewToScreen(viewPos + viewDir * len);
    // Clip the end to the screen.
    vec2 d = b.xy - a.xy;
    float tx = d.x > 0.0 ? (1.0 - a.x) / d.x : d.x < 0.0 ? -a.x / d.x : 1e9;
    float ty = d.y > 0.0 ? (1.0 - a.y) / d.y : d.y < 0.0 ? -a.y / d.y : 1e9;
    float tEnd = min(1.0, min(tx, ty));
    b = mix(a, b, tEnd);
    vec3 delta = b - a;
    float pixels = length(delta.xy * screenSize());
    if (pixels < 1.0) return vec3(0.0);
    // Steps grow along the ray: fine near the surface, coarse far away.
    float prevT = 0.0;
    for (int i = 0; i < steps; i++) {
        float t = pow((float(i) + dither) / float(steps), 1.6);
        vec3 p = a + delta * t;
        if (t * pixels < 3.0) { prevT = t; continue; }
        float scene = texture(depthTex, p.xy).r;
        if (scene < p.z) {
            float rayLin = linearDepth(p.z), sceneLin = linearDepth(scene);
            float thickness = max(0.35, rayLin * 0.06) + length(delta.xy) * 0.0;
            if (rayLin - sceneLin < thickness) {
                // Refine between the last two samples.
                float lo = prevT, hi = t;
                for (int j = 0; j < 5; j++) {
                    float mid = 0.5 * (lo + hi);
                    vec3 q = a + delta * mid;
                    if (texture(depthTex, q.xy).r < q.z) hi = mid; else lo = mid;
                }
                vec3 q = a + delta * hi;
                if (texture(depthTex, q.xy).r >= 1.0) return vec3(0.0);
                return vec3(q.xy, 1.0);
            }
        }
        prevT = t;
    }
#ifdef VOXY
    return traceFar(depthTex, viewPos, viewDir, len);
#endif
    return vec3(0.0);
}

float screenEdgeFade(vec2 uv) {
    vec2 e = min(uv, 1.0 - uv);
    return smoothstep(0.0, 0.06, min(e.x, e.y));
}

// Light arriving at a voxel the reflection ray hit.
vec3 shadeVoxelHit(vec3 hitPos, vec3 hitNormal, uint vox, vec3 lightDir, vec3 lightColor, float skyAmount) {
    int id = voxelId(vox);
    vec3 albedo = srgbToLinear(voxelColor(vox));
    if (isEmitter(id)) return emissiveRadiance(id, albedo, 1.0);
    vec3 surface = hitPos + hitNormal * 0.04;
    float NoL = max(dot(hitNormal, lightDir), 0.0);
    vec3 direct = NoL > 0.0 ? lightColor * NoL * shadowSimple(surface + hitNormal * 0.1) * (HAS_SKY ? smoothstep(0.0, 0.06, skyAmount) : 1.0) : vec3(0.0);
    float inside;
    vec3 lamp = volumeLight(hitPos + hitNormal * 0.55, inside);
    vec3 sky = skyIrradiance(hitNormal) * skyAmount;
    return albedo * (direct + lamp + sky) * INV_PI;
}

#endif
