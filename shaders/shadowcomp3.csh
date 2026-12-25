#version 430
// SnyderX - ripples, step 2 of 2: the surface moves, and boats press it down (B -> A).
layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;
const ivec3 workGroups = ivec3(32, 32, 1);
#include "/lib/common.glsl"
#include "/lib/ripples.glsl"
uniform sampler2D ripple_sampler_b;
layout(rgba16f) uniform writeonly image2D ripple_img_a;
uniform float frameTime;
uniform int frameCounter;
uniform ivec3 previousCameraPositionInt;

void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    ivec2 cam = ivec2(floor(cameraPositionFract.xz * RIP_CELLS));
    vec2 rel = vec2(ripWrap(p - ripBase() - cam + RIP / 2) - RIP / 2) / RIP_CELLS;
    vec4 s = texelFetch(ripple_sampler_b, p, 0);
    float dt = min(frameTime, 0.024);
    s.r += s.g * dt;
    float press = 1.0 - exp(-dt * 16.0 * s.a);
    s.r = mix(s.r, -0.40, press);
    s.g *= 1.0 - press;
    s.r *= exp(-dt * 0.25);
    // Calm at the border, where cells are handed on to the other side.
    s *= smoothstep(RIP_REACH, RIP_REACH - 4.0, length(rel));
    if (frameCounter < 3 || any(greaterThan(abs(cameraPositionInt - previousCameraPositionInt), ivec3(8))) || any(isnan(s)) || any(isinf(s))) s = vec4(0.0);
    imageStore(ripple_img_a, p, clamp(s, vec4(-4.0), vec4(4.0)));
}
