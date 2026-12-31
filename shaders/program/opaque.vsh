// SnyderX - vertex stage of everything opaque (terrain, block entities, entities, the hand...).
// Define one of PROG_TERRAIN, PROG_BLOCK, PROG_ENTITY, PROG_HAND, PROG_EMISSIVE, PROG_GENERIC before including.
#include "/lib/common.glsl"
#include "/lib/foliage.glsl"

in vec4 mc_Entity;
in vec4 at_tangent;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;

uniform mat4 gbufferModelViewInverse;
uniform int frameCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform int blockEntityId;
uniform int entityId;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 glcolor;
out vec3 normal;
out vec4 tangent;
out vec3 playerPos;
flat out int matId;
flat out vec2 texMid;
out vec2 texHalf;
out float plantHeight;      // 0 at the root, 1 at the tip

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    lmcoord = clamp((lmcoord - 1.0 / 32.0) * (16.0 / 15.0), 0.0, 1.0);
    if (!HAS_SKY) lmcoord.y = 0.0;
    glcolor = gl_Color;
    normal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    tangent = vec4(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * at_tangent.xyz), at_tangent.w < 0.0 ? -1.0 : 1.0);
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    playerPos = mat3(gbufferModelViewInverse) * viewPos.xyz + gbufferModelViewInverse[3].xyz;

    texMid = mc_midTexCoord;
    texHalf = abs((gl_TextureMatrix[0] * gl_MultiTexCoord0).xy - mc_midTexCoord);
    plantHeight = 1.0;
#if defined PROG_TERRAIN
    matId = int(mc_Entity.x + 0.5);
    bool upper = matId >= 1000;
    if (upper) matId -= 1000;
    if (isPlant(matId)) {
        plantHeight = matId == ID_COLUMN || matId == ID_KELP ? 0.75 : saturate(0.5 - at_midBlock.y / 64.0);
        if (matId == ID_TALL_PLANT || matId == ID_TALL_FLOWER) plantHeight = plantHeight * 0.65 + (upper ? 0.65 : 0.0);
    }
    if (mc_Entity.x < 0.5) matId = at_midBlock.w > 7.5 ? ID_EMIT_LAST : ID_SOLID;
#elif defined PROG_BLOCK
    matId = blockEntityId > 0 && blockEntityId < 200 ? blockEntityId : ID_BLOCK_ENTITY;
#elif defined PROG_ENTITY
    matId = entityId == ID_MOOSHROOM || entityId == ID_FISH || entityId == 67 || entityId == ID_SELF ? entityId : ID_ENTITY;      // 67: flames
#elif defined PROG_HAND
    matId = ID_HAND;
#elif defined PROG_EMISSIVE
    matId = ID_EMISSIVE_FX;
#else
    matId = ID_SOLID;
#endif
#if !defined PROG_TERRAIN && !defined PROG_HAND && !defined PROG_EMISSIVE
    if (entityId == ID_MOOSHROOM) matId = ID_MOOSHROOM;      // the mushrooms on its back are drawn as blocks
#endif

#if defined PROG_TERRAIN && defined WAVING
    vec3 sway = waving(matId, playerPos + cameraPosition + (matId == ID_COLUMN || matId == ID_KELP ? vec3(at_midBlock.x, 0.0, at_midBlock.z) / 64.0 : vec3(0.0)), at_midBlock.y / 64.0, frameTimeCounter, rainStrength, lmcoord.y);
    playerPos += sway;
    viewPos.xyz += sway * mat3(gbufferModelViewInverse);
#endif

    gl_Position = gl_ProjectionMatrix * viewPos;
#ifdef TAA
    gl_Position.xy += taaOffset(frameCounter) * 2.0 / vec2(viewWidth, viewHeight) * gl_Position.w;
#endif
}
