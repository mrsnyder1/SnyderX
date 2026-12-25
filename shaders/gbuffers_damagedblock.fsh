#version 430 compatibility
in vec2 texcoord;
in vec4 glcolor;
uniform sampler2D gtexture;
/* RENDERTARGETS: 1 */
layout(location = 0) out vec4 outAlbedo;
void main() {
    vec4 c = texture(gtexture, texcoord) * glcolor;
    if (c.a < 0.1) discard;
    outAlbedo = vec4(c.rgb, 1.0);
}
