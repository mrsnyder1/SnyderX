#version 430
// SnyderX - runs once: bakes the tiling noise the clouds are carved from. Texel 0 and texel 127 hold the same value, so
// the texture repeats without a seam. R = billowy low frequency shape, G, B, A = round lumps, small to smaller.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(16, 16, 16);
layout(rgba8) uniform image3D cloudnoise_img;

uvec3 h3(uvec3 v) {
    v = v * 1664525u + 1013904223u;
    v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
    v ^= v >> 16u;
    v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
    return v;
}
vec3 hash(ivec3 c, int period, uint seed) {
    c = ((c % period) + period) % period;
    return vec3(h3(uvec3(c) + seed) & 0xffffffu) / float(0xffffffu);
}
// Round lumps: 1 at a cell's centre, falling towards the borders.
float worley(vec3 p, int f, uint seed) {
    p *= float(f);
    ivec3 i = ivec3(floor(p)); vec3 fr = p - vec3(i);
    float d = 9.0;
    for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        ivec3 o = ivec3(x, y, z);
        vec3 q = vec3(o) + hash(i + o, f, seed) - fr;
        d = min(d, dot(q, q));
    }
    return clamp(1.0 - sqrt(d) * 0.95, 0.0, 1.0);
}
float gradient(vec3 p, int f, uint seed) {
    p *= float(f);
    ivec3 i = ivec3(floor(p)); vec3 fr = p - vec3(i);
    vec3 u = fr * fr * fr * (fr * (fr * 6.0 - 15.0) + 10.0);
    float r = 0.0;
    for (int k = 0; k < 8; k++) {
        ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2);
        vec3 g = hash(i + o, f, seed) * 2.0 - 1.0;
        vec3 w = mix(1.0 - u, u, vec3(o));
        r += dot(g, fr - vec3(o)) * w.x * w.y * w.z;
    }
    return r;
}
void main() {
    ivec3 px = ivec3(gl_GlobalInvocationID);
    vec3 p = vec3(px) / 127.0;
    float per = 0.0, a = 0.55; int f = 4;
    for (int i = 0; i < 4; i++) { per += a * gradient(p, f, uint(11 + i)); a *= 0.5; f *= 2; }
    per = clamp(per * 0.85 + 0.5, 0.0, 1.0);
    float w4 = worley(p, 4, 31u), w8 = worley(p, 8, 32u), w16 = worley(p, 16, 33u), w28 = worley(p, 28, 34u);
    float low = w4 * 0.6 + w8 * 0.28 + w16 * 0.12;
    float shape = clamp((per * 0.55 + low * 0.75) , 0.0, 1.0);
    imageStore(cloudnoise_img, px, vec4(shape, w4 * 0.62 + w8 * 0.38, w8 * 0.6 + w16 * 0.4, w16 * 0.55 + w28 * 0.45));
}
