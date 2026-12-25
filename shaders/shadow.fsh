#version 430 compatibility
// SnyderX - shadow casters. Clear glass lets the light through, stained glass and water colour it.
#include "/lib/common.glsl"

in vec2 texcoord;
in vec4 glcolor;
flat in int blockId;
uniform sampler2D gtexture;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 shadowColorOut;

void main() {
    vec4 c = texture(gtexture, texcoord) * glcolor;
    if (blockId == ID_GLASS || blockId == ID_GLASS_PANE) discard;
    if (blockId == ID_WATER) { shadowColorOut = vec4(0.50, 0.88, 1.00, 1.0); return; }
    if (blockId == ID_STAINED || blockId == ID_STAINED_PANE || blockId == ID_ICE || blockId == ID_SLIME || blockId == ID_HONEY) {
        vec3 lin = srgbToLinear(c.rgb);
        vec3 tint = lin / max(maxOf(lin), 0.05);
        shadowColorOut = vec4(mix(vec3(1.0), tint, blockId == ID_ICE ? 0.3 : 0.85), 1.0);
        return;
    }
    if (blockId == ID_TINTED) { shadowColorOut = vec4(vec3(0.12), 1.0); return; }
    if (c.a < 0.1) discard;
    shadowColorOut = vec4(1.0);
}
