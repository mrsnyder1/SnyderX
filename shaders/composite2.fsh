#version 430 compatibility
// SnyderX - the glow, at half resolution (scale.composite2 = 0.5), from the mip chain of the image. Out: colortex7.
#include "/lib/common.glsl"

const bool colortex6MipmapEnabled = true;

in vec2 texcoord;
uniform sampler2D colortex6;
uniform float viewWidth;
uniform float viewHeight;

/* RENDERTARGETS: 7 */
layout(location = 0) out vec4 outBloom;

vec3 tent(vec2 uv, float lod) {
    vec2 t = exp2(lod) / vec2(viewWidth, viewHeight);
    vec3 c = textureLod(colortex6, uv, lod).rgb * 4.0;
    c += (textureLod(colortex6, uv + vec2(t.x, 0.0), lod).rgb + textureLod(colortex6, uv - vec2(t.x, 0.0), lod).rgb
        + textureLod(colortex6, uv + vec2(0.0, t.y), lod).rgb + textureLod(colortex6, uv - vec2(0.0, t.y), lod).rgb) * 2.0;
    c += textureLod(colortex6, uv + t, lod).rgb + textureLod(colortex6, uv - t, lod).rgb
       + textureLod(colortex6, uv + vec2(t.x, -t.y), lod).rgb + textureLod(colortex6, uv + vec2(-t.x, t.y), lod).rgb;
    return c / 16.0;
}

void main() {
    vec3 bloom = vec3(0.0);
    float wsum = 0.0;
    for (int i = 1; i <= 7; i++) {
        float w = i <= 3 ? 1.25 : 1.0;
        bloom += tent(texcoord, float(i)) * w;
        wsum += w;
    }
    outBloom = vec4(bloom / wsum, 1.0);
}
