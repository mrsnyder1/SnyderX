#version 430 compatibility
#include "/lib/common.glsl"
#include "/lib/ripples.glsl"
in vec2 texcoord;
in vec4 glcolor;
in vec3 playerPos;
flat in int boat;
uniform sampler2D gtexture;
layout(r32ui) uniform uimage2D hull_img;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 shadowColorOut;
void main() {
    if (boat == 1 && length(playerPos.xz) < RIP_REACH) {
        int y = cameraPositionInt.y + int(floor(playerPos.y + cameraPositionFract.y));
        imageAtomicMax(hull_img, ripWrap(ripBase() + ivec2(floor(ripFloat(playerPos.xz)))), uint(clamp(8191 - 1024 - y, 1, 8191)));      // the lowest part counts
    }
    if ((texture(gtexture, texcoord) * glcolor).a < 0.1) discard;
    shadowColorOut = vec4(1.0);
}
