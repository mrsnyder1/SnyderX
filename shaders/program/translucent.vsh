// SnyderX - vertex stage of water, glass, ice and the other see-through blocks.
#include "/lib/common.glsl"

in vec4 mc_Entity;
in vec4 at_midBlock;
in vec4 at_tangent;

uniform mat4 gbufferModelViewInverse;
uniform int frameCounter;
uniform float viewWidth;
uniform float viewHeight;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 glcolor;
out vec3 normal;
out vec3 playerPos;
out vec3 blockCenter;
flat out int matId;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 1.0 / 32.0) * (16.0 / 15.0), 0.0, 1.0);
    if (!HAS_SKY) lmcoord.y = 0.0;
    glcolor = gl_Color;
    normal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    playerPos = mat3(gbufferModelViewInverse) * viewPos.xyz + gbufferModelViewInverse[3].xyz;
    blockCenter = playerPos + at_midBlock.xyz / 64.0;
    matId = int(mc_Entity.x + 0.5);
    if (mc_Entity.x < 0.5) matId = 0;
    gl_Position = gl_ProjectionMatrix * viewPos;
#ifdef TAA
    gl_Position.xy += taaOffset(frameCounter) * 2.0 / vec2(viewWidth, viewHeight) * gl_Position.w;
#endif
}
