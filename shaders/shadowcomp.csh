#version 430
// SnyderX - light propagation, step 1 of 2: moves last frame's light with the camera and spreads it once (A -> B).
#define SHIFT_VOLUME
#define WRITE_BRICKS                       // this pass also notes which groups of 8x8x8 voxels hold nothing solid
#define LIGHT_READ light_sampler_a
#define LIGHT_WRITE light_img_b
uniform sampler3D light_sampler_a;
layout(rgba16f) uniform image3D light_img_b;
#include "/lib/floodfill.glsl"
