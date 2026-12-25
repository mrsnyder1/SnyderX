#version 430 compatibility
// SnyderX - nothing: deferred2 paints the sky and the stars.
#include "/lib/common.glsl"
in vec4 glcolor;
uniform int renderStage;
uniform float rainStrength;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
void main() { discard; }
