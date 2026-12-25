#version 430
// SnyderX - the sky panorama for reflections: every pixel is redrawn once in 32 frames.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
const ivec3 workGroups = ivec3(24, 8, 1);

#define NO_PANORAMA
#include "/lib/common.glsl"
#include "/lib/clouds.glsl"
#if DAY_SKY == 1
#include "/lib/skyocean.glsl"
#endif

layout(rgba16f) uniform image2D pano_img;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform int frameCounter;

void main() {
    // Its time is that of the slowest ray, not of their number: so it rests every other frame.
    if (frameCounter > 64 && (frameCounter & 1) == 1) return;
    int f = (frameCounter > 64 ? frameCounter >> 1 : frameCounter) % 16;
    ivec2 px = ivec2(gl_GlobalInvocationID.xy) * 4 + ivec2(f & 3, (f >> 2) & 3);
    px.x = px.x % 768;
    if (px.y >= 256) return;
    vec2 uv = (vec2(px) + 0.5) / vec2(768.0, 256.0);
    float az = (uv.x - 0.5) * TAU, el = uv.y * uv.y * 0.5 * PI;
    vec3 dir = vec3(cos(el) * cos(az), sin(el), cos(el) * sin(az));
    vec3 c;
    if (!HAS_SKY) c = endDim > 0.5 ? endSky(dir, frameTimeCounter) : mood(M_FOG);
    else {
        vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
        c = skyGradient(dir, sunDir) + nightSky(dir, sunDir, 0.0);
        c += auroraLight(dir, sunDir, frameTimeCounter, 0.5, 16) * moodWeights().x * (1.0 - moodWeights().w);
#if DAY_SKY == 1
        c = oceanSky(c, cameraPosition, dir, sunDir, frameTimeCounter, 0.5, 0.006, true);
#endif
        float d;
        vec4 cl = renderClouds(cameraPosition, dir, 1e5, sunDir, frameTimeCounter, hash12(vec2(px)), 44, true, d);
        c = c * cl.a + cl.rgb;
    }
    imageStore(pano_img, px, vec4(min(c, vec3(8.0)), 1.0));
}
