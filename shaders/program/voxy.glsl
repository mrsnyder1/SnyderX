// SnyderX - far land drawn by the Voxy mod. It writes the same surface description as program/opaque.fsh, so deferred2 lights
// it like everything near. Water is written the same way (Voxy draws it before the lighting) and shaded in deferred2 too.
#define VOXY_PATCH
#include "/lib/common.glsl"
#include "/lib/materials.glsl"
#include "/lib/foliage.glsl"

layout(location = 0) out vec4 outAlbedo;
layout(location = 1) out vec4 outNormal;
layout(location = 2) out vec4 outMaterial;

void voxy_emitFragment(VoxyFragmentParameters p) {
    int id = int(p.customId);
    if (id >= 1000) id -= 1000;                                    // upper halves of tall plants
    if (id <= 0 || id >= ID_ENTITY) id = ID_SOLID;
    vec3 albedo = p.sampledColour.rgb * p.tinting.rgb;
#ifdef VOXY_WATER
    if (id != ID_WATER && p.sampledColour.a < 0.25) discard;       // clear glass
#endif
    uint axis = p.face >> 1;                                       // 0 up and down, 1 north and south, 2 west and east
    vec3 N = vec3(axis == 2u, axis == 0u, axis == 1u) * ((p.face & 1u) == 1u ? 1.0 : -1.0);
    if (isPlant(id)) N = vec3(0.0, 1.0, 0.0);
    vec2 lm = clamp((p.lightMap - 1.0 / 32.0) * (16.0 / 15.0), 0.0, 1.0);
    if (!HAS_SKY) lm.y = 0.0;

    vec4 v = vxProjInv * vec4(vec3(gl_FragCoord.xy / vec2(viewWidth, viewHeight), gl_FragCoord.z) * 2.0 - 1.0, 1.0);
    vec3 wp = (gbufferModelViewInverse * vec4(v.xyz / v.w, 1.0)).xyz + cameraPosition;
    albedo = blossom(id, albedo, wp);
    {
        float j = jungleTint(p.tinting.rgb);
        if (j > 0.0) albedo = mix(albedo, jungleGround(albedo, wp), j);
        float g = woodTint(p.tinting.rgb);
        if (g > 0.0) albedo = mix(albedo, woodGround(albedo, wp), g);
    }
    // The shade between leaves and at the roots of plants, averaged: single leaves are too small to see here.
    float ao = isLeaves(id) ? mix(1.0, 0.72, saturate(FOLIAGE_SHADE)) : isPlant(id) ? mix(1.0, 0.68, saturate(FOLIAGE_SHADE)) : 1.0;

    float smoothness, f0, metal;
    builtinMaterial(id, albedo, smoothness, f0, metal);
    float emission = isEmitter(id) ? emissiveMask(id, albedo) : isOre(id) ? oreMask(id, albedo) : 0.0;
    outAlbedo = vec4(albedo, ao);
    outNormal = vec4(encodeNormal(N), lm);
    outMaterial = vec4(smoothness, metal > 0.5 ? 1.0 : min(f0, 0.89), emission, float(id) / 255.0);
}
