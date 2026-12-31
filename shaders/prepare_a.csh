#version 430
// SnyderX - the fish of the ocean in the sky, all at once.
layout(local_size_x = 8, local_size_y = 5, local_size_z = 1) in;
const ivec3 workGroups = ivec3(6, 2, 1);
#include "/lib/common.glsl"
#if DAY_SKY == 1 && SKY_LIFE > 1
#include "/lib/skylife_write.glsl"
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform float frameTimeCounter;
void main() {
    if (!HAS_SKY || normalize(mat3(gbufferModelViewInverse) * sunPosition).y < -0.2) return;
    placeFish(int(gl_GlobalInvocationID.y), int(gl_GlobalInvocationID.x), frameTimeCounter);
}
#else
void main() {}
#endif
