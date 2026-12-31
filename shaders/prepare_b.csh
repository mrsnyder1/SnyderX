#version 430
// SnyderX - the moving webs of light and the shadows of the large animals, drawn once a frame instead of for every pixel.
layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;
const ivec3 workGroups = ivec3(48, 32, 1);
#include "/lib/common.glsl"
#if DAY_SKY == 1
#define WEB_WRITE
#include "/lib/skylight.glsl"
layout(rg16f) uniform writeonly image2D web_img;
uniform sampler2D life_sampler;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform mat4 gbufferModelViewInverse;
uniform float frameTimeCounter;

// Soft, because the light has come a long way through water. at: a place on the plane across the rays.
float shadeOf(vec2 at, vec3 lightDir, vec3 e1, vec3 e2) {
    float shade = 0.0;
    vec3 from = e1 * at.x + e2 * at.y;
    for (int k = 0; k < BIG_ANIMALS + 6; k++) {
        int i = k < BIG_ANIMALS ? k : k + 24;                                    // then the last whales and the giant rays
        vec4 a = texelFetch(life_sampler, ivec2(i, 0), 0);
        vec3 q = a.xyz - from;
        q -= lightDir * dot(q, lightDir);
        if (dot(q, q) > a.w * a.w * 0.42) continue;
        vec3 f = texelFetch(life_sampler, ivec2(i, 1), 0).xyz;
        f -= lightDir * dot(f, lightDir);
        float fl = max(length(f), 0.3), x = dot(q, f) / (fl * fl) / a.w;
        float y = length(q - f * x * a.w) / a.w;
        float wide = (i >= 16 && i < 24) || i >= 50 ? 0.34 : 0.10;
        float body = smoothstep(1.18, 0.62, length(vec2(x / 0.50, y / wide)));
        float fins = i >= 16 && i != 48 && i != 49 ? 0.0 : 0.7 * smoothstep(0.050, 0.015, abs(x + 0.20 + y * 0.55)) * smoothstep(0.34, 0.16, y);
        shade = max(shade, max(body, fins) * smoothstep(LIFE_AREA * 0.49, LIFE_AREA * 0.40, length(a.xz)));
    }
    return shade;
}

void main() {
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    if (!HAS_SKY || sunDir.y < -0.2) return;                                     // the ocean is gone at night
    ivec2 px = ivec2(gl_GlobalInvocationID.xy);
    vec4 c = vec4(0.0);
    if (px.x < int(WEB)) {
        if (px.y >= int(WEB + WEB_SMALL) || px.y >= int(WEB) && px.x >= int(WEB_SMALL)) return;
        vec2 uv = px.y < int(WEB) ? vec2(px) / (WEB - 1.0) : (vec2(px) - vec2(0.0, WEB)) / (WEB_SMALL - 1.0);                                        // the last pixel repeats the first
        c.x = pow(lightWeb(uv, frameTimeCounter * 0.55 + 3.0) * 2.4, 1.7);
        c.y = pow(lightWeb(uv, frameTimeCounter * 0.32 + 20.0) * 2.4, 1.7);
    } else if (SKY_LIFE > 0) {
        vec3 l = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition), e1, e2;
        shadePlane(l, e1, e2);
        c.x = shadeOf(((vec2(px) - vec2(WEB, 0.0) + 0.5) / SHADE * 2.0 - 1.0) * SHADE_REACH, l, e1, e2);
    }
    imageStore(web_img, px, c);
}
#else
void main() {}
#endif
