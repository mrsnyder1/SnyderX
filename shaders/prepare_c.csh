#version 430
// SnyderX - which animals could be seen in which direction: a coarse map of the sky, one bit for every body.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
const ivec3 workGroups = ivec3(8, 4, 1);
#include "/lib/common.glsl"
#if DAY_SKY == 1 && SKY_LIFE > 0
#define WEB_WRITE
#include "/lib/skylight.glsl"
layout(rgba32f) uniform image2D life_img;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;

vec3 toSky(vec2 c) {                                                             // the inverse of lifeMask() in lib/skyocean.glsl
    vec2 q = c / vec2(64.0, 32.0) * 2.0 - 1.0, p = vec2(q.x + q.y, q.x - q.y) * 0.5;
    return normalize(vec3(p.x, 1.0 - abs(p.x) - abs(p.y), p.y));
}

void main() {
    if (!HAS_SKY || normalize(mat3(gbufferModelViewInverse) * sunPosition).y < -0.2) return;
    ivec2 px = ivec2(gl_GlobalInvocationID.xy);
    vec3 dir = toSky(vec2(px) + 0.5);
    float wide = 0.0;                                                            // half the width of this cell
    for (int k = 0; k < 4; k++) wide = max(wide, acos(clamp(dot(dir, toSky(vec2(px) + vec2(k & 1, k >> 1))), -1.0, 1.0)));
    wide = wide * 1.10 + 0.005;
    uvec4 who = uvec4(0u);
    for (int b = 0; b < ANIMALS + JELLIES + SCHOOLS; b++) {
        bool school = b >= ANIMALS + JELLIES;
        vec4 a = imageLoad(life_img, school ? ivec2(b - ANIMALS - JELLIES, 3) : ivec2(b, 0));
        float size = school ? a.w : a.w * 0.60, way = length(a.xyz);
        if (way > size * 1.01 && acos(clamp(dot(a.xyz, dir) / way, -1.0, 1.0)) > asin(size / way) + wide) continue;
        who[b / 24] |= 1u << uint(b % 24);
    }
    imageStore(life_img, px + ivec2(0, 16), vec4(who));
}
#else
void main() {}
#endif
