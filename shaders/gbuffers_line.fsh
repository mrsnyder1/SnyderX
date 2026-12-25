#version 430 compatibility
// SnyderX - lines: the frame around the block you look at, fishing lines, hitboxes.
#include "/lib/common.glsl"
in vec4 glcolor;
in vec2 lmcoord;
/* RENDERTARGETS: 0,1,2,3 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outAlbedo;
layout(location = 2) out vec4 outNormal;
layout(location = 3) out vec4 outMaterial;
void main() {
    if (glcolor.a < 0.1) discard;
    // The game draws the frame in see-through black. Here it shines by itself: see deferred2.
    bool frame = maxOf(glcolor.rgb) < 0.01 && glcolor.a < 0.95;
    outColor = vec4(frame && SELECTION > 0 ? vec3(0.8) : srgbToLinear(glcolor.rgb) * 0.02, 1.0);
    outAlbedo = vec4(glcolor.rgb, 1.0);
    outNormal = vec4(encodeNormal(vec3(0.0, 1.0, 0.0)), lmcoord);
    outMaterial = vec4(0.0, 0.04, 0.0, float(frame ? ID_FRAME : ID_SOLID) / 255.0);
}
