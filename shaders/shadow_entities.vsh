#version 430 compatibility
// SnyderX - shadows of entities. Boats also leave their outline on the water (lib/ripples.glsl).
#define SHADOW_PASS
#include "/lib/common.glsl"
#include "/lib/shadows.glsl"
uniform mat4 shadowModelViewInverse;
uniform int entityId;
out vec2 texcoord;
out vec4 glcolor;
out vec3 playerPos;
flat out int boat;
void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    boat = entityId == ID_BOAT ? 1 : 0;
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    playerPos = (shadowModelViewInverse * viewPos).xyz;
    gl_Position = gl_ProjectionMatrix * viewPos;
    gl_Position.xy = distortShadow(gl_Position.xy);
}
