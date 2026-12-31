#version 430 compatibility
// SnyderX - drawn over the finished scene: beams of light between the clouds, and lights that float in the air.
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/magic.glsl"
#include "/lib/underwater.glsl"
#include "/lib/bioglow.glsl"
#include "/lib/wood.glsl"
#include "/lib/jungle.glsl"
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;

in vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D colortex5;
uniform sampler2D colortex9;
uniform sampler2D depthtex0;
uniform vec3 sunPosition;
uniform float frameTimeCounter;
uniform int frameCounter;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
    vec3 color = texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb;
    float depth = texture(depthtex0, texcoord).r;
    vec3 playerPos = viewToPlayer(sceneToView(texcoord, depth));
    float dist = isSky(texcoord, depth) ? 1e5 : length(playerPos);
    vec3 dir = normalize(playerPos);
    if (isEyeInWater == 1 && depth >= 0.56) {
        float open = HAS_SKY ? float(eyeBrightnessSmooth.y) / 240.0 : 0.3;
        vec3 T = waterTransmittance(dist), sd = normalize(mat3(gbufferModelViewInverse) * sunPosition);
        vec3 beams = texture(colortex5, texcoord * floor(screenSize() * 0.5) / screenSize()).rgb;
        color = color * T + waterGlow(dir, sd, cameraPosition.y, open) * (1.0 - T) + mix(beams, dot(beams, vec3(0.333)) * vec3(0.01, 0.11, 0.13), float(NIGHT_SEA) * moodWeights().x);
        if (SEA_GLOW > 0.0) color += plankton(cameraPosition, dir, min(dist, 60.0), frameTimeCounter) * SEA_GLOW * mix(0.25, 1.0, seaDark(open)) * 0.9;
        outColor = vec4(max(color, 0.0), 1.0);
        return;
    }
    if (depth < 0.56 || !HAS_SKY) { outColor = vec4(color, 1.0); return; }
    vec4 w = moodWeights();
    float eyeSky = float(eyeBrightnessSmooth.y) / 240.0;

    // Beams: how much open sky lies between this pixel and the sun or moon on screen?
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 key = keyDirection(sunDir);
    vec3 kv = mat3(gbufferModelView) * key;
    if (LIGHT_SHAFTS > 0.0 && kv.z < -0.05 && isEyeInWater == 0) {
        vec2 kp = viewToScreen(kv * 100.0).xy;
        float mu = saturate(dot(dir, key));
        float reach = pow(mu, 5.0) * smoothstep(-0.05, -0.35, kv.z);
        if (reach > 0.005) {
            vec2 halfRes = floor(screenSize() * 0.5);
            float dither = ign(gl_FragCoord.xy, frameCounter), sum = 0.0, wsum = 0.0;
            float beside = 0.5 * smoothstep(0.02, 0.25, eyeSky);       // what lies outside of the picture is rock when in a cave
            for (int i = 0; i < 20; i++) {
                float t = (float(i) + dither) / 20.0;
                vec2 uv = mix(texcoord, kp, t);
                if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) { sum += beside * (1.0 - 0.6 * t); wsum += 1.0 - 0.6 * t; continue; }
                float open = texture(colortex9, clamp(uv * halfRes, vec2(0.5), halfRes - 0.5) / screenSize()).g;
                float k = 1.0 - 0.6 * t;
                sum += open * k; wsum += k;
            }
            float beam = sum / wsum;
            color += mood(M_GLOW) * beam * beam * reach * LIGHT_SHAFTS * mix(0.20, 0.30, max(w.y, summer())) * (1.0 - w.w) * mix(1.0, 0.45, saturate(1.0 - dist / 400.0));
        }
    }
    float under = smoothstep(0.02, 0.35, eyeSky), wood = WOOD * under, jungle = JUNG * under * smoothstep(0.995, 0.85, eyeSky);
    if (max(wood, jungle) > 0.0 && isEyeInWater == 0) {
        // Blue wisps in the dark forest, golden sparks and fireflies in the jungle.
        float pix = 1.4 / (screenSize().y * gbufferProjection[1][1]), g = jungle / (wood + jungle);
        vec3 tintA = mix(vec3(0.05, 0.50, 1.00), vec3(1.00, 0.62, 0.12), g), tintB = mix(vec3(0.22, 0.82, 1.00), vec3(0.62, 1.00, 0.20), g);
        vec3 wisps = woodWisps(cameraPositionInt, cameraPositionFract, dir, min(dist, 95.0), pix, frameTimeCounter, 17, true, tintA, tintB)
                   + woodWisps(cameraPositionInt, cameraPositionFract, dir, min(dist, 50.0), pix, frameTimeCounter, 22, false, tintA, tintB);
        color += wisps * (wood * DARK_FOREST * mix(1.0, 0.7, w.x) + jungle * JUNGLE * mix(0.60, 0.95, w.x)) * (1.0 - 0.5 * w.w);
    }
    if (MOTES > 0.0 && max(wood, jungle) < 0.5 && isEyeInWater == 0 && w.w < 0.9)
        color += floatingLights(cameraPosition, dir, min(dist, 90.0), frameTimeCounter, w.x, w.y * (1.0 - w.x)) * MOTES * eyeSky * (1.0 - w.w) * mix(0.8, 1.15, w.x);
    outColor = vec4(max(color, 0.0), 1.0);
}
