#version 430 compatibility
#include "/lib/common.glsl"
uniform int frameCounter;
uniform float viewWidth, viewHeight;
out vec4 glcolor;
out vec2 lmcoord;
void main() {
    glcolor = gl_Color;
    lmcoord = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 1.0 / 32.0) * (16.0 / 15.0), 0.0, 1.0);
    gl_Position = ftransform();
#ifdef TAA
    gl_Position.xy += taaOffset(frameCounter) * 2.0 / vec2(viewWidth, viewHeight) * gl_Position.w;
#endif
}
