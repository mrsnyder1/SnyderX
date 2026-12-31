#version 430 compatibility
// SnyderX - shadow map, and voxelization of the terrain around the camera for the ray traced effects.
#define SHADOW_PASS
#include "/lib/common.glsl"
#include "/lib/shadows.glsl"
#include "/lib/voxel.glsl"
#include "/lib/foliage.glsl"

in vec4 mc_Entity;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;

uniform mat4 shadowModelViewInverse;
uniform int renderStage;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform sampler2D gtexture;
layout(r32ui) uniform uimage3D voxel_img;

out vec2 texcoord;
out vec4 glcolor;
flat out int blockId;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    blockId = int(mc_Entity.x);
    if (blockId >= 1000) blockId -= 1000;      // upper half of a tall plant
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;

    bool terrain = renderStage == MC_RENDER_STAGE_TERRAIN_SOLID || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT
                || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED || renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT;
    if (terrain && gl_VertexID % 4 == 0) {
        vec3 playerPos = (shadowModelViewInverse * viewPos).xyz;
        vec3 toCenter = at_midBlock.xyz / 64.0;
        ivec3 v = ivec3(floor(playerToVoxel(playerPos + toCenter)));
        if (inVolume(v)) {
            int id = blockId;
            // Faces that do not lie on the block's boundary belong to slabs, stairs, panes, plants, torches...
            float faceDist = abs(dot(-toCenter, normalize(gl_Normal)));
            bool partial = faceDist < 0.49;
            if (id <= 0) id = at_midBlock.w > 0.5 ? ID_EMIT_LAST : ID_SOLID;
            vec3 color = textureLod(gtexture, mc_midTexCoord, 4.0).rgb * gl_Color.rgb;
            if (isLeaves(id)) color = blossom(id, color, playerPos + cameraPosition);
            if (gl_Color.g > gl_Color.r) {
                float j = jungleTint(gl_Color.rgb);
                if (j > 0.0) color = mix(color, jungleGround(color, playerPos + cameraPosition), j);
                float g = woodTint(gl_Color.rgb);
                if (g > 0.0) color = mix(color, woodGround(color, playerPos + cameraPosition), g);
            }
            imageAtomicMax(voxel_img, v, packVoxel(id, color, partial));
        }
    }

#ifdef WAVING
    if (terrain) {
        vec3 wp = (shadowModelViewInverse * viewPos).xyz;
        vec3 sway = waving(blockId, wp + cameraPosition + (blockId == ID_COLUMN || blockId == ID_KELP ? vec3(at_midBlock.x, 0.0, at_midBlock.z) / 64.0 : vec3(0.0)), at_midBlock.y / 64.0, frameTimeCounter, rainStrength, 1.0);
        viewPos.xyz += sway * mat3(shadowModelViewInverse);
    }
#endif
    gl_Position = gl_ProjectionMatrix * viewPos;
    gl_Position.xy = distortShadow(gl_Position.xy);
}
