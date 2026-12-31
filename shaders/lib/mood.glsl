// SnyderX - the palette. Instead of simulating an atmosphere, every colour of light, sky, cloud and water is painted by
// hand for four moods (azure day, coral and gold, magenta dusk, cobalt night) and blended by the height of the sun.
// prepare.csh writes the blend for this frame into mood_img; everything else reads it from there.
#ifndef MOOD_GLSL
#define MOOD_GLSL

#define M_SUN 0
#define M_MOON 1
#define M_AMB_UP 2
#define M_AMB_SIDE 3
#define M_FOG 4
#define M_ZENITH 5
#define M_MID 6
#define M_HORIZON 7
#define M_GLOW 8
#define M_CLOUD_LIT 9
#define M_CLOUD_MID 10
#define M_CLOUD_SHADE 11
#define M_CLOUD_AWAY 12
#define M_WEIGHTS 13      // night, gold (incl. dusk), day, rain
#define M_WATER_DEEP 14
#define M_WATER_SHALLOW 15
#define M_COUNT 16

#ifndef MOOD_WRITE
uniform sampler2D mood_sampler;
vec3 mood(int i) { return texelFetch(mood_sampler, ivec2(i, 0), 0).rgb; }
vec4 moodWeights() { return texelFetch(mood_sampler, ivec2(M_WEIGHTS, 0), 0); }
// How much of the anime summer midday there is right now: 0 except while the sun is high in a clear sky.
float summer() { vec4 w = moodWeights(); return w.z * (1.0 - w.x) * (1.0 - w.w) * SUMMER * float(HAS_SKY); }
// Caves and closed rooms do not know what time it is. eyeSky: how much sky reaches the camera, 0..1.
float underground(float eyeSky) { return HAS_SKY ? 1.0 - smoothstep(0.02, 0.30, eyeSky) : 0.0; }
vec3 sunlight() { return mood(M_SUN); }
vec3 moonlight() { return mood(M_MOON); }
vec3 skyIrradianceUp() { return mood(M_AMB_UP); }
vec3 skyIrradianceSide() { return mood(M_AMB_SIDE); }
vec3 skyAverage() { return mood(M_FOG); }
vec3 skyIrradiance(vec3 n) {
    vec3 up = skyIrradianceUp(), side = skyIrradianceSide();
    return n.y >= 0.0 ? mix(side, up, n.y) : mix(side, side * 0.45, -n.y);
}
#endif
#endif
