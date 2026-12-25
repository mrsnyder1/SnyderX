#version 430 compatibility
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
    outColor = vec4(srgbToLinear(glcolor.rgb) * 0.02, 1.0);
    outAlbedo = vec4(glcolor.rgb, 1.0);
    outNormal = vec4(encodeNormal(vec3(0.0, 1.0, 0.0)), lmcoord);
    outMaterial = vec4(0.0, 0.04, 0.0, float(ID_SOLID) / 255.0);
}
