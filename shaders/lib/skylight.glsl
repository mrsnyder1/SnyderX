// SnyderX - the light that falls through the ocean in the sky: moving webs of light, and where that ocean is.
#ifndef SKYLIGHT_GLSL
#define SKYLIGHT_GLSL
#include "/lib/common.glsl"

const float OCEAN_LOW = 370.0;          // height of its underside
const float OCEAN_DEEP = 820.0;         // from there up to its surface
const float LIFE_AREA = 2000.0;         // the animals repeat after this distance (a divisor of 30000, where Iris wraps the camera position)
const int ANIMALS = 54, JELLIES = 9, BIG_ANIMALS = 24, SCHOOLS = 10, SCHOOL_FISH = 48;

// However high you fly, the ocean stays above you.
float oceanAbove(float camY) { return max(OCEAN_LOW - camY, 150.0); }

// Light focused by waves; repeats after 1. About 0.13 on average, 0.45 and more on the bright lines.
float lightWeb(vec2 uv, float t) {
    vec2 p = mod(uv * TAU, TAU) - 250.0, i = p;
    float c = 1.0;
    for (int n = 0; n < 4; n++) {
        float tt = t * (1.0 - 3.5 / float(n + 1));
        i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
        c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / 0.005), p.y / (cos(i.y + tt) / 0.005)));
    }
    c = 1.17 - pow(c / 4.0, 1.4);
    return min(pow(abs(c), 8.0), 2.5);
}
// The web on the ground, seen along the rays of the sun.
float skyCaustics(vec3 wp, vec3 lightDir, float time) {
    vec2 p = wp.xz - lightDir.xz / max(lightDir.y, 0.25) * (wp.y - 64.0);
    p += 1.6 * vec2(sin(p.y * 0.09 + time * 0.25), cos(p.x * 0.08 - time * 0.21));
    float fine = pow(lightWeb(p / 12.0, time * 0.55 + 3.0) * 2.4, 1.7);
    float wide = pow(lightWeb(mat2(0.80, 0.60, -0.60, 0.80) * p / 29.0 + 0.37, time * 0.32 + 20.0) * 2.4, 1.7);
    return min(fine * 0.75 + wide * 0.60, 2.2);      // thin bright nets, about 0.3 on average
}
#endif
