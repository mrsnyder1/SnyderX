#version 430 compatibility
// SnyderX - the finish: sharpening or brush strokes, the dreamy glow, exposure, colour, vignette.
#include "/lib/common.glsl"
#include "/lib/buffers.glsl"
#include "/lib/mood.glsl"
#include "/lib/grade.glsl"

in vec2 texcoord;
uniform sampler2D colortex6;
uniform sampler2D colortex7;
uniform sampler2D exposure_sampler;
uniform float viewWidth;
uniform float viewHeight;
uniform int frameCounter;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

layout(location = 0) out vec4 outColor;

vec3 sharpened(vec2 uv) {
    vec2 t = 1.0 / vec2(viewWidth, viewHeight);
    vec3 c = texture(colortex6, uv).rgb;
    if (SHARPEN <= 0.0) return c;
    vec3 n = texture(colortex6, uv + vec2(0.0, t.y)).rgb, s = texture(colortex6, uv - vec2(0.0, t.y)).rgb;
    vec3 e = texture(colortex6, uv + vec2(t.x, 0.0)).rgb, w = texture(colortex6, uv - vec2(t.x, 0.0)).rgb;
    vec3 lo = min(c, min(min(n, s), min(e, w))), hi = max(c, max(max(n, s), max(e, w)));
    return clamp(c + (4.0 * c - n - s - e - w) * 0.25 * float(SHARPEN), lo, hi);
}

#if PAINTERLY > 0
// Kuwahara filter: every pixel takes the colour of the calmest of the four areas around it, which leaves flat dabs of
// paint with crisp borders.
vec3 painted(vec2 uv) {
    const int R = PAINTERLY == 1 ? 2 : 4;
    vec2 t = vec2(viewHeight / 1080.0) / vec2(viewWidth, viewHeight);
    vec3 best = vec3(0.0); float bestVar = 1e9;
    for (int q = 0; q < 4; q++) {
        vec2 s = vec2((q & 1) * 2 - 1, (q >> 1) * 2 - 1);
        vec3 m = vec3(0.0), m2 = vec3(0.0);
        for (int y = 0; y <= R; y++) for (int x = 0; x <= R; x++) {
            vec3 c = sqrt(texture(colortex6, uv + vec2(x, y) * s * t).rgb);
            m += c; m2 += c * c;
        }
        float n = float((R + 1) * (R + 1));
        m /= n; m2 = m2 / n - m * m;
        float v = m2.r + m2.g + m2.b;
        if (v < bestVar) { bestVar = v; best = m; }
    }
    return best * best;
}
#endif

void main() {
#if PAINTERLY > 0
    vec3 color = painted(texcoord);
#else
    vec3 color = sharpened(texcoord);
#endif
    // Below the ground the finish is always the same, whatever the sun does.
    float cave = isEyeInWater == 1 ? 0.0 : underground(float(eyeBrightnessSmooth.y) / 240.0);
    vec4 w = mix(moodWeights(), vec4(0.5, 0.0, 0.0, 0.0), cave);
    float noon = summer() * (1.0 - cave);
    float exposure = texelFetch(exposure_sampler, ivec2(0), 0).r;
    vec3 bloom = texture(colortex7, texcoord * 0.5).rgb;
    // The glow of a dream: lights bleed softly over everything around them (screen blend keeps the darks deep).
    float amount = mix(0.10, 0.24, w.x) * DREAM_GLOW;
    exposure *= 1.0 + 0.10 * noon;
    color *= exposure; bloom *= exposure;
    color = mix(color, bloom, amount * 0.45) + max(bloom - mix(0.35, 0.08, w.x), 0.0) * amount * 0.9;

    color = finish(color, w, noon);

    vec2 d = (texcoord - 0.5) * vec2(viewWidth / viewHeight, 1.0);
    color *= mix(vec3(1.0), vec3(0.50, 0.54, 0.66), saturate(pow(dot(d, d) * 0.80, 1.5)) * VIGNETTE * (1.0 - 0.65 * noon));

    color = linearToSrgb(color);
    color += (ign(gl_FragCoord.xy, frameCounter) - 0.5) / 255.0;
    outColor = vec4(saturate(color), 1.0);
}
