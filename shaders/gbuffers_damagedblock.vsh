#version 430 compatibility
#include "/lib/common.glsl"
uniform int frameCounter;
uniform float viewWidth, viewHeight;
out vec2 texcoord;
out vec4 glcolor;
void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    gl_Position = ftransform();
#ifdef TAA
    gl_Position.xy += taaOffset(frameCounter) * 2.0 / vec2(viewWidth, viewHeight) * gl_Position.w;
#endif
}
