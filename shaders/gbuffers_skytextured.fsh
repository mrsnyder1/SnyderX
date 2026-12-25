#version 430 compatibility
// SnyderX - custom sky textures of resource packs only; deferred2 paints the sun and the moon.
#include "/lib/common.glsl"
in vec2 texcoord;
in vec4 glcolor;
uniform sampler2D gtexture;
uniform int renderStage;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
void main() {
    if (renderStage == MC_RENDER_STAGE_SUN || renderStage == MC_RENDER_STAGE_MOON) discard;
    vec4 c = texture(gtexture, texcoord) * glcolor;
    outColor = vec4(srgbToLinear(c.rgb) * c.a * 0.6, 1.0);
}
