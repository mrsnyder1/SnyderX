#version 430
// SnyderX - automatic exposure. Gentle outdoors, stronger underground.
layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);

#include "/lib/common.glsl"

uniform sampler2D colortex0;
uniform float frameTime;
uniform int frameCounter;
uniform ivec2 eyeBrightnessSmooth;
layout(r32f) uniform image2D exposure_img;

shared float sums[256];
shared float weights[256];

void main() {
    uint i = gl_LocalInvocationIndex;
    vec2 cell = vec2(gl_LocalInvocationID.xy);
    float s = 0.0, w = 0.0;
    for (int k = 0; k < 4; k++) {
        vec2 uv = (cell * 2.0 + vec2(k & 1, k >> 1) + 0.5) / 32.0;
        uv = mix(vec2(0.04), vec2(0.96), uv);
        float lum = luminance(textureLod(colortex0, uv, 0.0).rgb);
        // Centre weighted, highlights clipped so a single lamp does not darken the frame.
        float cw = exp(-dot(uv - 0.5, uv - 0.5) * 5.0);
        s += log2(clamp(lum, 1e-5, 6.0)) * cw;
        w += cw;
    }
    sums[i] = s; weights[i] = w;
    barrier();
    for (uint stride = 128u; stride > 0u; stride >>= 1) {
        if (i < stride) { sums[i] += sums[i + stride]; weights[i] += weights[i + stride]; }
        barrier();
    }
    if (i == 0u) {
        float avgLum = exp2(sums[0] / weights[0]);
        // The palette is painted at the brightness it should have on screen: only help the eye a little outdoors,
        // more in caves and dark rooms.
        float target = pow(0.11 / max(avgLum, 1e-5), 0.22);
        target = clamp(target, 0.75, 1.15);
        float dark = 1.0 - smoothstep(0.0, 0.5, float(HAS_SKY) * float(eyeBrightnessSmooth.y) / 240.0);
        target = mix(target, clamp(pow(0.09 / max(avgLum, 1e-5), 0.62), 0.6, 9.0), dark);
        if (IN_NETHER) target = clamp(pow(0.055 / max(avgLum, 1e-5), 0.25), 0.8, 1.6);      // deep shadows belong here
        target *= exp2(EXPOSURE_BIAS);
        float prev = imageLoad(exposure_img, ivec2(0)).r;
        float rate = target > prev ? 1.1 : 2.2;   // eyes adapt to light faster than to dark
        float e = prev <= 0.0 || isnan(prev) || frameCounter < 4 ? target : exp(mix(log(prev), log(target), 1.0 - exp(-frameTime * rate)));
        imageStore(exposure_img, ivec2(0), vec4(e));
    }
}
