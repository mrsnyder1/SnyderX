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
// The webs are drawn once a frame by prepare_b.csh into the corner of web_img (they repeat after 1), and small, for the air, below it.
const float WEB = 256.0, WEB_SMALL = 64.0, SHADE = 512.0, SHADE_REACH = 640.0;      // sizes of these tiles and of the map of shadows, how far the shadows of the animals are drawn
#ifndef WEB_WRITE
uniform sampler2D web_sampler;
vec2 webs(vec2 uv, bool small) { return textureLod(web_sampler, (fract(uv) * ((small ? WEB_SMALL : WEB) - 1.0) + 0.5 + vec2(0.0, small ? WEB : 0.0)) / vec2(768.0, 512.0), 0.0).xy; }
#endif
// Two directions across the rays of the sun: the plane in which the shadows of the animals are drawn.
void shadePlane(vec3 l, out vec3 a, out vec3 b) { a = normalize(cross(l, abs(l.z) < 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0))); b = cross(a, l); }

#ifndef WEB_WRITE
// The web on the ground, seen along the rays of the sun.
float skyCaustics(vec3 wp, vec3 lightDir, float time, bool small) {
    vec2 p = wp.xz - lightDir.xz / max(lightDir.y, 0.25) * (wp.y - 64.0);
    p += 1.6 * vec2(sin(p.y * 0.09 + time * 0.25), cos(p.x * 0.08 - time * 0.21));
    float fine = webs(p / 12.0, small).x;
    float wide = webs(mat2(0.80, 0.60, -0.60, 0.80) * p / 29.0 + 0.37, small).y;
    return min(fine * 0.75 + wide * 0.60, 2.2);      // thin bright nets, about 0.3 on average
}
// Shadow of the large animals on the ground, looked up in the right part of web_img.
float lifeShadow(vec3 playerPos, vec3 lightDir) {
    if (SKY_LIFE == 0 || lightDir.y < 0.12) return 1.0;
    vec3 a, b;
    shadePlane(lightDir, a, b);
    vec2 q = vec2(dot(playerPos, a), dot(playerPos, b)) / SHADE_REACH;
    float edge = max(abs(q.x), abs(q.y));
    if (edge > 0.99) return 1.0;
    float shade = textureLod(web_sampler, (vec2(WEB, 0.0) + (q * 0.5 + 0.5) * SHADE) / vec2(768.0, 512.0), 0.0).x;
    return 1.0 - 0.80 * shade * smoothstep(0.99, 0.90, edge);
}
#endif
#endif
