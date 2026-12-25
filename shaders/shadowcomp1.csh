#version 430
// SnyderX - light propagation, step 2 of 2: spreads it again (B -> A). Everything else reads A.
#define LIGHT_READ light_sampler_b
#define LIGHT_WRITE light_img_a
uniform sampler3D light_sampler_b;
layout(rgba16f) uniform image3D light_img_a;
#include "/lib/floodfill.glsl"
