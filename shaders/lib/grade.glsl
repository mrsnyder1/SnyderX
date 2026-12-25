// SnyderX - the finish: a curve that keeps colours pure instead of bleaching them, blue in the shadows, warmth in the
// lights, and a push of vibrance.
#ifndef GRADE_GLSL
#define GRADE_GLSL
#include "/lib/common.glsl"

// Straight up to the shoulder, then easing towards 1.
vec3 shoulder(vec3 x) { const float s = 0.52; return mix(x, s + (1.0 - s) * (1.0 - exp(-(x - s) / (1.0 - s))), step(s, x)); }

vec3 finish(vec3 c, vec4 w) {
    vec3 per = shoulder(c);
    float peak = maxOf(c);
    vec3 hue = c * (shoulder(vec3(peak)).x / max(peak, 1e-5));
    hue = mix(hue, vec3(1.0), smoothstep(1.6, 9.0, peak) * 0.75);     // the very brightest lights do turn white
    c = mix(per, hue, 0.55);
    // Vibrance: dull colours gain more than those already pure.
    float y = luminance(c), sat = (maxOf(c) - minOf(c)) / max(maxOf(c), 1e-4);
    float noon = summer();
    c = max(mix(vec3(y), c, 1.0 + VIBRANCE * (mix(0.42, 0.14, sat) + 0.10 * noon)), 0.0);
    // Split tone.
    float lo = 1.0 - smoothstep(0.0, 0.22, y), hi = smoothstep(0.30, 0.95, y);
    c += VIBRANCE * lo * mix(vec3(0.0000, 0.0010, 0.0080), vec3(0.0, 0.0006, 0.0045), w.x);
    c *= mix(vec3(1.0), mix(vec3(1.0, 1.0, 1.02), vec3(1.05, 0.99, 0.94), w.y * (1.0 - w.x)), hi * VIBRANCE);
    // Contrast in perceptual space.
    vec3 g = pow(saturate(c), vec3(1.0 / 2.2));
    vec3 s = g * g * (3.0 - 2.0 * g);
    g = mix(g, s, 0.55 - 0.05 * noon + (CONTRAST - 1.0) * 1.5);
    return pow(saturate(g), vec3(2.2));
}
#endif
