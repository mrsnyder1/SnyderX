// SnyderX - shared constants and helpers.
#ifndef COMMON_GLSL
#define COMMON_GLSL

#include "/lib/settings.glsl"

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float INV_PI = 0.31830988618;

// Material ids (block.properties). The same numbers are stored in the voxel volume.
// Is there a real sky here? From Minecraft 1.21.11 on the End reports skylight too, so hasSkylight alone will not do.
#ifdef VOXY_PATCH
#define HAS_SKY (vxSky > 0.5)           // Voxy declares the uniforms itself (voxy.json)
#else
uniform bool hasSkylight;
uniform float endDim;
#define HAS_SKY (hasSkylight && endDim < 0.5)
#define IN_NETHER (!hasSkylight && endDim < 0.5)
#endif

#define ID_SOLID        1
#define ID_LEAVES       2
#define ID_PLANT        3
#define ID_TALL_PLANT   4
#define ID_SPRUCE       5
#define ID_CHERRY       6
#define ID_BIRCH        7
#define ID_WATER        8
#define ID_ICE          9
#define ID_GLASS        10
#define ID_GLASS_PANE   11
#define ID_STAINED      12
#define ID_STAINED_PANE 13
#define ID_TINTED       14
#define ID_SLIME        15
#define ID_HONEY        16
#define ID_PORTAL       17
#define ID_FLOWER       18
#define ID_TALL_FLOWER  19
#define ID_IRON         20
#define ID_GOLD         21
#define ID_COPPER       22
#define ID_COPPER_OLD   23
#define ID_NETHERITE    24
#define ID_METAL_PART   25
#define ID_MUSHROOM     26
#define ID_SHROOM_BLOCK 27
#define ID_CORAL        28
#define ID_CORAL_BLOCK  29
#define ID_POLISHED     30
#define ID_QUARTZ       31
#define ID_GEM          32
#define ID_OBSIDIAN     33
#define ID_GLAZED       34
#define ID_CONCRETE     35
#define ID_PRISMARINE   36
#define ID_PACKED_ICE   37
#define ID_SNOW         38
#define ID_SAND         39
#define ID_WET_STONE    40
#define ID_COLUMN       41      // sugar cane, vines: plants stacked in columns
#define ID_KELP         42
#define ID_JUNGLE_LOG   43
#define ID_LAVA         64
// Light sources 64..127 (see emitterColor in lib/materials.glsl)
#define ID_END_PORTAL   89
#define ID_PORTAL_FRAME 95
#define ID_EMIT_FIRST   64
#define ID_EMIT_LAST    127
// Ids written by non-terrain programs
#define ID_ENTITY       200
#define ID_HAND         201
#define ID_EMISSIVE_FX  202
#define ID_BLOCK_ENTITY 203
#define ID_MOOSHROOM    204
#define ID_FISH         205
#define ID_FRAME        206     // the frame around the block you look at
#define ID_BOAT         207
#define ID_SELF         208     // the player you control, in third person

bool isPlant(int id) { return id == ID_PLANT || id == ID_TALL_PLANT || id == ID_FLOWER || id == ID_TALL_FLOWER || id == ID_MUSHROOM || id == ID_CORAL || id == ID_COLUMN || id == ID_KELP; }
bool isLeaves(int id) { return id == ID_LEAVES || id == ID_SPRUCE || id == ID_CHERRY || id == ID_BIRCH; }

float sq(float x) { return x * x; }
float pow2(float x) { return x * x; }
float pow4(float x) { x *= x; return x * x; }
float pow5(float x) { float x2 = x * x; return x2 * x2 * x; }
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec2 saturate(vec2 x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float linearStep(float a, float b, float x) { return saturate((x - a) / (b - a)); }

vec3 srgbToLinear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 linearToSrgb(vec3 c) { c = max(c, 0.0); return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }

// Octahedral normal encoding into [0,1]^2.
vec2 encodeNormal(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return e * 0.5 + 0.5;
}
vec3 decodeNormal(vec2 e) {
    e = e * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}

// Noise. Interleaved gradient noise animated with the golden ratio; R2 for sequences.
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
float ign(vec2 p, int frame) { return fract(ign(p) + float(frame % 64) * 0.618033989); }
vec2 r2(int n) { return fract(vec2(0.7548776662, 0.5698402910) * float(n) + 0.5); }
float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
vec2 hash22(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }
float hash13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
uint hashU(uint x) { x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16; return x; }

float valueNoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash12(i), b = hash12(i + vec2(1, 0)), c = hash12(i + vec2(0, 1)), d = hash12(i + vec2(1, 1));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float valueNoise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = f * f * (3.0 - 2.0 * f);
    float n000 = hash13(i), n100 = hash13(i + vec3(1, 0, 0)), n010 = hash13(i + vec3(0, 1, 0)), n110 = hash13(i + vec3(1, 1, 0));
    float n001 = hash13(i + vec3(0, 0, 1)), n101 = hash13(i + vec3(1, 0, 1)), n011 = hash13(i + vec3(0, 1, 1)), n111 = hash13(i + vec3(1, 1, 1));
    return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y), mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}
float fbm(vec2 p, int octaves) {
    float s = 0.0, a = 0.5;
    for (int i = 0; i < octaves; i++) { s += a * valueNoise(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p; a *= 0.5; }
    return s;
}

// A random direction in the cosine weighted hemisphere around n.
vec3 cosineHemisphere(vec3 n, vec2 u) {
    float phi = TAU * u.x, r = sqrt(u.y);
    vec3 t = normalize(abs(n.y) < 0.99 ? cross(n, vec3(0, 1, 0)) : cross(n, vec3(1, 0, 0)));
    vec3 b = cross(n, t);
    return normalize(t * cos(phi) * r + b * sin(phi) * r + n * sqrt(1.0 - u.y));
}

mat3 tbnFrom(vec3 n) {
    vec3 t = normalize(abs(n.y) < 0.99 ? cross(vec3(0, 1, 0), n) : cross(vec3(1, 0, 0), n));
    return mat3(t, cross(n, t), n);
}

// Halton(2,3) sub-pixel jitter for temporal anti-aliasing, in pixels (-0.5..0.5).
vec2 taaOffset(int frame) {
    int i = frame % 8 + 1;
    float h2 = 0.0, h3 = 0.0, f = 0.5;
    for (int k = i; k > 0; k /= 2) { h2 += f * float(k % 2); f *= 0.5; }
    f = 1.0 / 3.0;
    for (int k = i; k > 0; k /= 3) { h3 += f * float(k % 3); f /= 3.0; }
    return vec2(h2, h3) - 0.5;
}

#endif
