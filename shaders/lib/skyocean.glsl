// SnyderX - an ocean instead of a sky. The world lies under a clear sea: its rippling underside hangs above the clouds, sunlight
// breaks through the surface far above, and whales, orcas, dolphins, sharks, rays, turtles and schools of fish swim in between.
// The animals are solid shapes (distance fields) found by walking along the ray, so they turn, bend and take the light.
#ifndef SKYOCEAN_GLSL
#define SKYOCEAN_GLSL
#include "/lib/skylight.glsl"
#include "/lib/clouds.glsl"

uniform sampler2D life_sampler;

float finShape(vec3 p, float span, float chord, float sweep, float thick) {      // p: x forward, y through the fin, z along it
    float s = clamp(p.z / span, 0.0, 1.0);
    float c = chord * (1.0 - 0.80 * s * s) * 0.5;
    vec3 q = vec3(abs(p.x + sweep * pow(s, 1.4) * span) - c, abs(p.y) - thick * (1.0 - 0.75 * s), abs(p.z - span * 0.5) - span * 0.5);
    return (length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0)) * 0.75;
}
float blend(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float limb(vec3 p, vec3 a, vec3 b, float r) { vec3 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r; }

// Distance to an animal of length 1 that looks along +x, with y up. ph: phase of its stroke.
float animalShape(vec3 p, int kind, float ph) {
    if (kind == 4) {                                                             // manta ray: beating wings
        float z = abs(p.z), w = clamp(z / 0.56, 0.0, 1.0);
        p.y -= 0.17 * w * w * sin(ph - w * 1.5) + 0.03 * sin(ph + 0.6);
        float c = 0.24 * pow(1.0 - w, 0.75) + 0.004;
        vec3 q = vec3(abs(p.x - 0.12 + 0.30 * w * w) - c, abs(p.y) - 0.050 * pow(1.0 - w, 1.3) - 0.003, z - 0.56);
        float d = (length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0)) * 0.6;
        d = blend(d, limb(p, vec3(-0.10, 0.0, 0.0), vec3(-0.50, 0.01, 0.02 * sin(ph)), 0.007), 0.03);
        return blend(d, limb(vec3(p.x, p.y, z), vec3(0.32, 0.0, 0.075), vec3(0.42, -0.02, 0.060), 0.013), 0.04);
    }
    if (kind == 5) {                                                             // turtle
        vec3 e = vec3(0.29, 0.105, 0.225);
        vec3 s = p - vec3(-0.03, 0.0, 0.0);
        s.y *= s.y < 0.0 ? 1.8 : 1.0;
        float d = (length(s / e) - 1.0) * 0.105;
        d = blend(d, limb(p, vec3(0.22, 0.0, 0.0), vec3(0.37, 0.015, 0.0), 0.050), 0.04);
        float flap = sin(ph), z = abs(p.z);
        vec3 a = vec3(p.x - 0.17, p.y + 0.02 - flap * 0.45 * max(z - 0.13, 0.0), z - 0.12);
        d = min(d, finShape(a, 0.36, 0.15, 0.55 + 0.25 * cos(ph), 0.017));
        return min(d, finShape(vec3(p.x + 0.25, p.y + 0.02, z - 0.08), 0.15, 0.12, 0.9, 0.014));
    }
    //                       humpback                      orca                          dolphin                       shark
    vec4 body = kind == 0 ? vec4(0.105, 0.36, 0.80, 0.02) : kind == 1 ? vec4(0.105, 0.40, 0.72, 0.13) : kind == 2 ? vec4(0.085, 0.38, 0.75, 0.085) : vec4(0.084, 0.37, 0.98, 0.120);      // girth, widest at, bluntness, dorsal fin
    vec4 fins = kind == 0 ? vec4(0.29, 0.085, 0.45, 0.17) : kind == 1 ? vec4(0.135, 0.095, 0.40, 0.14) : kind == 2 ? vec4(0.120, 0.065, 0.80, 0.125) : vec4(0.185, 0.090, 0.75, 0.17);   // chest fins: length, width, sweep; tail
    float u = 0.5 - p.x, far_ = clamp(u, 0.0, 1.05);
    float bend = pow(far_, 1.7) * sin(ph - far_ * 2.6);
    if (kind == 3) p.z -= 0.075 * bend; else p.y -= (kind == 2 ? 0.080 : 0.062) * bend - 0.02 * sin(ph) * (1.0 - far_);
    float r = body.x * pow(max(sin(PI * pow(clamp(u, 0.0, 1.0), -0.6931 / log(body.y))), 0.0), body.z) + 0.009 * smoothstep(0.0, 0.1, u);
    float d = (length(vec2(p.y * (p.y < 0.0 ? 1.10 : 1.0), p.z)) - r) * 0.72;
    float over = max(abs(p.x) - 0.5, 0.0);
    if (over > 0.0) d = length(vec2(max(d, 0.0), over));
    if (kind == 2) d = blend(d, limb(p, vec3(0.44, -0.012, 0.0), vec3(0.535, -0.020, 0.0), 0.013), 0.03);
    if (kind == 0) d = blend(d, limb(p, vec3(0.25, -0.025, 0.0), vec3(0.47, -0.012, 0.0), 0.042), 0.05);                      // the heavy jaw
    // Chest fins, pointing out and a little down.
    float z = abs(p.z), out_ = z - body.x * 0.62;
    float droop = kind == 0 ? 0.35 + 0.18 * sin(ph * 1.0 + 1.0) : 0.55;
    vec3 a = vec3(p.x - (kind == 0 ? 0.20 : 0.21), p.y + 0.030 + droop * max(out_, 0.0), out_);
    d = blend(d, finShape(a, fins.x, fins.y, fins.z, 0.011), 0.025);
    // Fin on the back.
    vec3 b = vec3(p.x - (kind == 0 ? -0.18 : 0.05), p.z, p.y - body.x * (kind == 0 ? 0.62 : 0.82));
    d = blend(d, finShape(b, body.w, kind == 0 ? 0.07 : 0.115, kind == 1 ? 0.45 : 0.80, 0.009), 0.018);
    // Tail: upright in sharks, flat in whales and dolphins.
    vec3 t = kind == 3 ? vec3(p.x + 0.455, p.z, p.y) : vec3(p.x + 0.455, p.y, p.z);
    float up = kind == 3 && t.z < 0.0 ? 0.62 : 1.0;
    t.z = abs(t.z);
    return blend(d, finShape(t, fins.w * up, 0.10, 0.72, 0.010), 0.020);
}

vec3 animalColor(vec3 p, vec3 n, int kind, float seed) {
    float under = smoothstep(0.25, -0.45, n.y + p.y * 4.0), spots = valueNoise3(p * 34.0 + seed);
    float fine = valueNoise3(p * 90.0 + seed);
    if (kind == 0) {
        vec3 c = mix(vec3(0.035, 0.050, 0.070), vec3(0.42, 0.48, 0.50), under * smoothstep(0.30, 0.62, spots + 0.22));
        if (abs(p.z) > 0.09) c = mix(c, vec3(0.52, 0.57, 0.58), under * 0.8);
        float groove = 0.5 + 0.5 * cos(atan(p.z, -p.y) * 34.0);
        c *= 1.0 - 0.55 * pow(groove, 3.0) * under * smoothstep(0.02, 0.12, p.x) * smoothstep(0.10, 0.07, abs(p.z));
        return c * (0.75 + 0.5 * fine);
    }
    if (kind == 1) {
        float white = smoothstep(-0.030, -0.040, p.y - 0.030 * smoothstep(-0.05, -0.25, p.x)) * step(abs(p.z), 0.085) * smoothstep(-0.36, -0.30, p.x);
        white = max(white, smoothstep(1.0, 0.8, length((vec3(p.x, p.y, abs(p.z)) - vec3(0.31, 0.030, 0.062)) / vec3(0.050, 0.018, 0.05))));
        return mix(mix(vec3(0.010, 0.013, 0.018), vec3(0.16), smoothstep(0.05, 0.0, length(p.xz - vec2(-0.06, 0.0)) - 0.03) * step(0.05, p.y)), vec3(0.72), white);
    }
    if (kind == 2) return mix(vec3(0.085, 0.120, 0.160), vec3(0.56, 0.58, 0.58), smoothstep(0.010, -0.030, p.y + 0.015 * sin(p.x * 14.0))) * (0.9 + 0.2 * fine);
    if (kind == 3) return mix(vec3(0.095, 0.120, 0.135), vec3(0.62, 0.63, 0.60), smoothstep(-0.006, -0.018, p.y + 0.012 * (spots - 0.5))) * (0.85 + 0.3 * fine) * (1.0 - 0.6 * smoothstep(0.35, 0.9, sin(p.x * 330.0)) * step(0.225, p.x) * step(p.x, 0.300) * step(abs(p.y), 0.035));      // gills
    if (kind == 4) return mix(vec3(0.020, 0.026, 0.036), vec3(0.60, 0.62, 0.62), under * smoothstep(0.62, 0.42, spots * 0.4 + abs(p.z) * 0.9));
    vec2 q = p.xz * 13.0; vec2 cell = floor(q); float m = 9.0, m2 = 9.0;
    for (int i = 0; i < 9; i++) { vec2 g = cell + vec2(i % 3, i / 3) - 1.0; float l = length(q - g - 0.25 - 0.5 * hash22(g)); if (l < m) { m2 = m; m = l; } else m2 = min(m2, l); }
    float plate = smoothstep(0.03, 0.16, m2 - m);
    bool shell = length((p - vec3(-0.03, 0.0, 0.0)).xz / vec2(0.285, 0.22)) < 1.0;
    vec3 c = shell ? mix(vec3(0.30, 0.27, 0.14), vec3(0.150, 0.085, 0.030), plate) : mix(vec3(0.40, 0.38, 0.24), vec3(0.10, 0.12, 0.07), plate);
    return mix(c, vec3(0.62, 0.56, 0.36), under * 0.8);
}

struct Sea { vec3 deep; vec3 bright; vec3 sun; vec3 fall; };      // colours of this hour; fall = how fast each colour fades with distance
Sea seaNow(vec3 sunDir) {
    vec4 w = moodWeights();
    Sea s;
    float day = saturate(w.z), gold = saturate(w.y) * (1.0 - w.x);
    s.deep = mix(mix(vec3(0.003, 0.048, 0.112), vec3(0.002, 0.042, 0.150), day), vec3(0.010, 0.030, 0.090), smoothstep(0.05, -0.12, sunDir.y));
    s.bright = mix(vec3(0.080, 0.330, 0.420), vec3(0.110, 0.540, 0.760), day) * mix(0.35, 1.0, smoothstep(-0.10, 0.25, sunDir.y));
    s.sun = sunlight() / max(maxOf(sunlight()), 0.3) * mix(vec3(1.0, 0.85, 0.75), vec3(0.90, 1.0, 0.92), day);
    float dim = 1.0 - 0.45 * w.w;
    s.deep *= dim; s.bright *= dim; s.sun *= 1.0 - 0.85 * w.w;
    s.fall = vec3(1.0 / 420.0, 1.0 / 1150.0, 1.0 / 1500.0);
    return s;
}
vec3 inWater(Sea s, float way, float light) { return s.deep * (0.55 + 1.3 * light) * (1.0 - exp(-way * s.fall * 1.5)); }

// The space each kind of animal needs through its whole stroke, measured from the shapes, with a little room.
const vec3 BOX_LOW[7] = vec3[7](vec3(-0.62, -0.24, -0.39), vec3(-0.60, -0.16, -0.24), vec3(-0.59, -0.15, -0.21), vec3(-0.62, -0.17, -0.29), vec3(-0.54, -0.20, -0.60), vec3(-0.43, -0.22, -0.52), vec3(-0.29, -0.53, -0.29));
const vec3 BOX_HIGH[7] = vec3[7](vec3(0.55, 0.16, 0.39), vec3(0.53, 0.27, 0.24), vec3(0.58, 0.22, 0.21), vec3(0.53, 0.23, 0.29), vec3(0.47, 0.20, 0.60), vec3(0.45, 0.18, 0.52), vec3(0.29, 0.45, 0.29));
// Where a ray enters and leaves that box; x > y: it misses.
vec2 boxSpan(vec3 ro, vec3 rd, int kind) {
    vec3 inv = 1.0 / mix(rd, vec3(1e-6), lessThan(abs(rd), vec3(1e-6)));
    vec3 a = (BOX_LOW[kind] - ro) * inv, b = (BOX_HIGH[kind] - ro) * inv, lo = min(a, b), hi = max(a, b);
    return vec2(maxOf(lo), minOf(hi));
}

// Who could be seen in this direction? One bit for every body (24 in each number), drawn into a coarse map of the sky by prepare_c.csh.
uvec4 lifeMask(vec3 dir) {
    vec2 p = dir.xz / (abs(dir.x) + abs(dir.y) + abs(dir.z));
    ivec2 c = ivec2(clamp((vec2(p.x + p.y, p.x - p.y) * 0.5 + 0.5) * vec2(64.0, 32.0), vec2(0.0), vec2(63.0, 31.0)));
    return uvec4(texelFetch(life_sampler, c + ivec2(0, 16), 0) + 0.5);
}

// Nearest animal along the ray. Returns colour and how much of the pixel it covers; t = its distance.
vec4 animals(uvec4 who, vec3 dir, vec3 sunDir, Sea sea, float time, float pixel, out float t) {
    vec4 best = vec4(0.0); t = 1e9;
    for (int word = 0; word < 3; word++) for (uint left = word < 2 ? who[word] : who.z & 63u; left != 0u; left &= left - 1u) {
        int i = word * 24 + findLSB(left);
        vec4 a = texelFetch(life_sampler, ivec2(i, 0), 0);
        float along = dot(a.xyz, dir), size = a.w * 0.60;
        float miss = dot(a.xyz, a.xyz) - along * along;
        if (along < 0.0 || miss > size * size) continue;
        float half_ = sqrt(size * size - miss);
        if (along - half_ > t) continue;
        float gone = smoothstep(LIFE_AREA * 0.49, LIFE_AREA * 0.40, length(a.xz));
        if (gone <= 0.0) continue;
        vec4 fw = texelFetch(life_sampler, ivec2(i, 1), 0), uk = texelFetch(life_sampler, ivec2(i, 2), 0);
        int kind = int(uk.w + 0.5);
        mat3 m = mat3(fw.xyz, uk.xyz, cross(fw.xyz, uk.xyz));                    // animal to world
        vec3 ro = -a.xyz * m / a.w, rd = dir * m;
        vec2 span = boxSpan(ro, rd, kind);
        float s = max((along - half_) / a.w, span.x), end = min((along + half_) / a.w, span.y);
        if (s > end) continue;
        float near = 1e9, at = s, px = pixel * along / a.w;
        for (int k = 0; k < 40; k++) {
            float d = animalShape(ro + rd * s, kind, fw.w);
            if (d < near) { near = d; at = s; }
            if (d < px * 0.35 || s > end) break;
            s += max(d, 0.002);
        }
        float cover = saturate(1.35 - near / max(px, 1e-5)) * gone;
        if (cover <= 0.01) continue;
        vec3 p = ro + rd * at;
        vec2 e = vec2(1.0, -1.0) * max(0.004, px);
        vec3 n = normalize(e.xyy * animalShape(p + e.xyy, kind, fw.w) + e.yyx * animalShape(p + e.yyx, kind, fw.w)
                         + e.yxy * animalShape(p + e.yxy, kind, fw.w) + e.xxx * animalShape(p + e.xxx, kind, fw.w));
        vec3 albedo = animalColor(p, n, kind, float(i) * 3.7);
        vec3 N = m * n, W = m * p * a.w;
        float web = lightWeb((W.xz + W.y * 0.4) / 75.0 + float(i) * 0.13, time * 0.6);
        // Light from the surface above, blue light from all sides, and a green shimmer from the land below.
        vec3 light = sea.bright * (0.30 + 0.45 * N.y + 0.15 * N.y * N.y) + sea.deep * 1.2 + vec3(0.26, 0.34, 0.24) * pow(saturate(0.30 - 0.70 * N.y), 1.5) * smoothstep(0.0, 0.3, sunDir.y) * (0.6 + 0.8 * web);
        light += sea.sun * max(dot(N, normalize(sunDir + vec3(0.0, 0.35, 0.0))), 0.0) * (0.70 + 2.2 * web);
        vec3 c = albedo * light;
        float rim = pow(saturate(1.0 + dot(N, dir)), 3.0);
        c += (sea.bright * 0.35 + sea.sun * 0.15 * pow(saturate(dot(dir, sunDir)), 3.0)) * rim * (0.35 + 0.65 * saturate(N.y + 0.4));
        t = at * a.w; best = vec4(c, cover);
        if (cover < 0.99) t += a.w * 0.2;
    }
    return best;
}

// ---- Jellyfish: glass bells full of light. They are not solid, so the ray gathers light all the way through them. ----
vec3 jellyTint(int i, float k) {      // k: 0 bell .. 1 tips of the tentacles
    int c = i % 6;
    vec3 a = c == 0 ? vec3(1.00, 0.16, 0.52) : c == 1 ? vec3(0.10, 0.72, 1.00) : c == 2 ? vec3(1.00, 0.42, 0.08) : c == 3 ? vec3(0.50, 0.18, 1.00) : c == 4 ? vec3(0.12, 1.00, 0.56) : vec3(1.00, 0.22, 0.20);
    vec3 b = c == 0 ? vec3(0.52, 0.20, 1.00) : c == 1 ? vec3(0.62, 0.25, 1.00) : c == 2 ? vec3(1.00, 0.12, 0.42) : c == 3 ? vec3(0.10, 0.70, 1.00) : c == 4 ? vec3(0.10, 0.50, 1.00) : vec3(1.00, 0.66, 0.16);
    return mix(a, b, smoothstep(0.0, 0.8, k));
}

vec4 jelly(vec3 ro, vec3 rd, float s, float end, float ph, int id, float dither, float px) {
    vec4 acc = vec4(0.0);                                                        // light gathered, how much is covered
    float beat = pow(0.5 + 0.5 * sin(ph), 2.0), rim = 0.20;
    float R = 0.235 * (1.0 - 0.20 * beat), H = 0.185 * (1.0 + 0.16 * beat);
    s += dither * 0.012;
    for (int k = 0; k < 56; k++) {
        if (s > end || acc.a > 0.97) break;
        vec3 p = ro + rd * s;
        float r = length(p.xz), an = atan(p.z, p.x), y = p.y - rim;
        // Bell: a thin dome, its edge in soft scallops.
        float e = (length(vec2(r / R, y / H)) - 1.0) * min(R, H);
        float hem = -0.028 - 0.010 * cos(an * 16.0);
        float shell = max(abs(e) - 0.004, hem - y), inside = max(e, hem - y);
        // Four glowing rings under the dome.
        float qa = mod(an + 0.785, 1.5708) - 0.785;
        vec2 q = vec2(cos(qa), sin(qa)) * r - vec2(0.085 * R / 0.235, 0.0);
        float heart = length(vec2(length(q) - 0.040, y - 0.055)) - 0.012;
        // Frilled arms from the middle, tentacles from the edge; both trail behind the beat of the bell.
        float down = clamp(-y / 0.68, 0.0, 1.0), lag = sin(ph - down * 5.0);
        vec2 drift = vec2(sin(ph * 0.5 + down * 4.0 + float(id)), cos(ph * 0.4 + down * 3.3)) * 0.070 * down;
        vec2 c = p.xz - drift;
        float ca = atan(c.y, c.x), cr = length(c);
        float aa = mod(ca + down * 1.8 + 0.785, 1.5708) - 0.785;
        vec2 arm = vec2(cos(aa), sin(aa)) * cr - vec2(0.034 + 0.030 * down + 0.012 * lag, 0.0);
        float frill = 0.010 * sin(y * 95.0 + ca * 3.0 + ph) * (1.0 - down);
        float arms = max(length(arm * vec2(1.0, 0.55)) - 0.026 * (1.0 - 0.85 * down) - frill, max(y - 0.05, -0.52 - y)) * 0.6;
        float ta = mod(ca + 0.1309 + 0.10 * sin(down * 9.0 - ph), 0.2618) - 0.1309;
        float tr = R * 0.96 * (1.0 - 0.42 * down * down) + 0.028 * lag * sqrt(down);
        float thin = max(0.0032 * (1.0 - 0.5 * down), px * 0.6);
        float strings = max(length(vec2(cr - tr, ta * max(cr, 0.02))) - thin, max(y + 0.015, -0.69 - y));
        float d = min(min(shell, heart), min(arms, strings));
        float ds = clamp(d * 0.62, 0.0045, 0.06);
        float ribs = 0.45 + 0.55 * pow(0.5 + 0.5 * cos(an * 16.0), 4.0);
        float edge = smoothstep(0.045, 0.0, abs(y - hem));
        vec3 bell = jellyTint(id, 0.05), low = jellyTint(id, 0.25 + 0.75 * down);
        float wShell = smoothstep(0.006, 0.0, shell) * (13.0 + 20.0 * ribs * smoothstep(0.25, 0.9, r / R) + 45.0 * edge);
        float wIn = smoothstep(0.004, -0.02, inside) * 2.2;
        float wHeart = smoothstep(0.008, -0.004, heart) * 60.0;
        float wArm = smoothstep(0.006, -0.006, arms) * 34.0 * (1.0 - 0.6 * down);
        float wStr = smoothstep(thin, 0.0, strings) * 95.0 * (1.0 - 0.75 * down);
        float w = wShell + wIn + wHeart + wArm + wStr;
        if (w > 0.0) {
            float run = pow(0.5 + 0.5 * sin(down * 16.0 - ph * 2.0 + float(id)), 3.0);       // light running down the arms
            vec3 g = bell * (wShell * 0.85 + wIn * 0.8) + mix(bell, vec3(1.0, 0.92, 0.80), 0.55) * wHeart * 1.5
                   + low * (wArm * (0.75 + 0.9 * run) + wStr * (0.9 + 1.3 * run)) + mix(bell, vec3(1.0), 0.45) * smoothstep(0.006, 0.0, shell) * edge * 30.0;
            float a = 1.0 - exp(-w * ds);
            acc.rgb += (1.0 - acc.a) * a * g / w;
            acc.a += (1.0 - acc.a) * a;
        }
        s += ds;
    }
    return acc;
}

// All jellyfish in front of tMax, laid over the colour behind them.
vec3 jellies(uint who, vec3 col, vec3 dir, vec3 sunDir, Sea sea, float tMax, float t0, float light, float dither, float pixel, inout float body) {
    // Far ones first: three passes over distance bands keep overlapping ones in order.
    for (int band = who == 0u ? -1 : 2; band >= 0; band--) for (uint left = who; left != 0u; left &= left - 1u) {
        int i = findLSB(left);
        vec4 a = texelFetch(life_sampler, ivec2(ANIMALS + i, 0), 0);
        float along = dot(a.xyz, dir), size = a.w * 0.60;
        int mine = along < 520.0 ? 0 : along < 800.0 ? 1 : 2;
        float miss = dot(a.xyz, a.xyz) - along * along;
        if (mine != band || along < 0.0 || miss > size * size) continue;
        float half_ = sqrt(size * size - miss);
        float gone = smoothstep(LIFE_AREA * 0.49, LIFE_AREA * 0.40, length(a.xz));
        if (gone <= 0.0 || along - half_ > tMax) continue;
        vec4 fw = texelFetch(life_sampler, ivec2(ANIMALS + i, 1), 0); vec3 u = texelFetch(life_sampler, ivec2(ANIMALS + i, 2), 0).xyz;
        mat3 m = mat3(fw.xyz, u, cross(fw.xyz, u));
        vec2 span = boxSpan(-a.xyz * m / a.w, dir * m, 6);
        float s0 = max(max(along - half_, 0.0) / a.w, span.x), s1 = min(min(along + half_, tMax) / a.w, span.y);
        if (s0 > s1) continue;
        vec4 j = jelly(-a.xyz * m / a.w, dir * m, s0, s1, fw.w, i, dither, pixel * along / a.w);
        j *= gone;
        if (j.a <= 0.002) continue;
        float way = max(along - t0, 0.0);
        // Their own light, and the light of the surface shining through the glass.
        vec3 shine = j.rgb * (0.55 + 0.55 * maxOf(sea.bright) + 0.35 * light);
        col = col * (1.0 - 0.80 * j.a) + shine * exp(-way * sea.fall * 0.40) + inWater(sea, way * 0.30, light) * j.a * 0.6;
        body = max(body, j.a * 0.8);
    }
    return col;
}

// Schools: every fish is a small silhouette with a beating tail.
vec4 schools(uint who, vec3 dir, Sea sea, float time, float pixel, float tMax, out float t) {
    vec4 best = vec4(0.0); t = 1e9;
    for (uint left = who; left != 0u; left &= left - 1u) {
        int s = findLSB(left);
        vec4 c = texelFetch(life_sampler, ivec2(s, 3), 0);
        float along = dot(c.xyz, dir);
        if (along < 0.0 || along - c.w > tMax || dot(c.xyz, c.xyz) - along * along > c.w * c.w) continue;
        float gone = smoothstep(LIFE_AREA * 0.49, LIFE_AREA * 0.40, length(c.xz));
        if (gone <= 0.0) continue;
        vec4 h = texelFetch(life_sampler, ivec2(s, 4), 0);
        for (int i = 0; i < SCHOOL_FISH; i++) {
            vec4 f = texelFetch(life_sampler, ivec2(i, 5 + s), 0);
            vec3 at = c.xyz + f.xyz;
            float tf = dot(at, dir);
            vec3 q = dir * tf - at;
            if (dot(q, q) > f.w * f.w * 0.4 || tf > tMax) continue;
            vec3 fwd = h.w > 0.5 ? normalize(vec3(-f.z, 0.0, f.x)) : h.xyz;
            vec3 flat_ = fwd - dir * dot(fwd, dir);
            float fl = max(dot(flat_, flat_), 0.06);
            float x = dot(q, flat_) / fl / f.w;                                  // -0.5 tail .. 0.5 nose
            vec3 r = q - flat_ * x * f.w;
            vec3 sideways = normalize(cross(fwd, dir) + 1e-4);
            float y = dot(r, sideways) / f.w;
            y -= 0.05 * sin(time * 8.0 + float(i) * 1.9 - x * 5.0) * (0.5 - x);
            float body = 0.115 * sqrt(max(1.0 - sq((x - 0.08) / 0.42), 0.0));
            float tail = x < -0.24 ? (-0.24 - x) * 0.62 * step(-0.5, x) : 0.0;
            float px = pixel * tf / f.w;
            float cover = saturate((max(body, tail) - abs(y)) / px + 0.5) * gone * step(-0.52, x) * step(x, 0.52);
            if (cover <= best.a * 0.99) continue;
            float flash = pow(0.5 + 0.5 * sin(time * 0.9 + float(i) * 2.7 + f.x * 0.05), 6.0);
            vec3 col = sea.bright * (0.13 + 0.95 * flash) + sea.deep * 0.5 + sea.sun * flash * 0.22;
            best = vec4(col, cover); t = tf;
        }
    }
    return best;
}

// How much of the sky is ocean in this direction: near the horizon a strip of open air remains.
float oceanCover(vec3 dir) { return smoothstep(0.055, 0.26, dir.y) * (1.0 - smoothstep(0.15, 0.85, moodWeights().x)); }

// Slope of the waves on the underside: twelve trains of waves, each pushed along by the ones before it.
vec2 waveSlope(vec2 p, float time, float way) {
    vec2 g = vec2(0.0);
    float len = 560.0, w = 1.0, a = 0.7;
    for (int i = 0; i < 12; i++) {
        vec2 d = vec2(cos(a), sin(a));
        float k = TAU / len, x = dot(d, p) * k + time * sqrt(k) * 3.2 + a * 5.0;
        float e = exp(sin(x) - 1.0), dx = e * cos(x);
        p -= d * dx * len * 0.085 * w;
        g += d * dx * w * saturate(len / (way * 0.022) - 0.4);
        a += 2.39996; len *= 0.765; w *= 0.93;
    }
    return g * 0.30;
}

// The sky in one direction. alive: with the animals.
vec3 oceanSky(vec3 air, vec3 cam, vec3 dir, vec3 sunDir, float time, float dither, float pixel, bool alive) {
    float cover = oceanCover(dir);
    if (cover <= 0.001) return air;
    Sea sea = seaNow(sunDir);
    float t0 = oceanAbove(cam.y) / dir.y;
    vec2 p0 = cam.xz + dir.xz * t0;
    // The underside: long swells and small ripples bend what lies behind.
    float keep = exp(-t0 / 1500.0);
    vec2 g = waveSlope(p0, time, t0);
    vec3 d1 = normalize(dir + vec3(g.x, 0.0, g.y) * 0.20);
    d1 = normalize(vec3(d1.x, max(d1.y, 0.10), d1.z));
    float mu = saturate(dot(d1, sunDir)), mu0 = saturate(dot(dir, sunDir));

    // The surface far above, from beneath: a bright, torn window overhead, dark mirror towards the sides.
    float way = OCEAN_DEEP / d1.y;
    vec2 p1 = p0 + d1.xz * way;
    vec2 bent = p1 + 190.0 * vec2(cloudNoise(vec3(p1 / 1700.0, 0.1 + time * 0.004)).r, cloudNoise(vec3(p1 / 1700.0 + 0.5, 0.6 + time * 0.004)).r);
    float web = lightWeb(bent / 1500.0, time * 0.20) + 0.45 * lightWeb(mat2(0.6, 0.8, -0.8, 0.6) * bent / 700.0, time * 0.28 + 9.0);
    float folds = cloudNoise(vec3(bent / 1250.0, 0.45 + time * 0.005)).r;
    float window = smoothstep(0.62, 1.12, d1.y + (folds - 0.5) * 1.5 + 0.08 * web);
    vec3 above = sea.bright * (0.03 + 1.15 * window * (0.22 + 0.78 * web) + 0.045 * web);
    vec3 blaze = sea.sun * (pow(mu, 14.0) * 0.60 * (0.25 + web) + pow(mu, 40.0) * 1.7 + pow(mu, 260.0) * 5.0);
    float light = 0.25 * window + 0.75 * pow(mu0, 3.0);
    // A low sun shines through less water than the open sky does and keeps its gold.
    vec3 col = above * exp(-way * sea.fall * 0.62) + inWater(sea, way, light) + blaze * exp(-way * sea.fall * mix(0.16, 0.50, moodWeights().z));

    // Drifting veils of turquoise light inside the water.
    float mid = 330.0 / dir.y;
    vec2 pm = p0 + dir.xz * mid;
    vec2 wm = pm + 420.0 * (vec2(cloudNoise(vec3(pm / 2300.0, 0.3)).r, cloudNoise(vec3(pm / 2300.0, 0.8)).r) - 0.5) + time * 5.0;
    float veil = smoothstep(0.80, 1.0, 1.0 - abs(cloudNoise(vec3(wm / 2500.0, 0.52 + time * 0.002)).r * 2.0 - 1.0));
    col += sea.bright * veil * (0.03 + 0.10 * cloudNoise(vec3(wm / 420.0, 0.9)).r) * exp(-mid / 1700.0);

    // Life.
    float body = 0.0;
    if (alive && SKY_LIFE > 0) {
        vec3 look = normalize(dir + vec3(g.x, 0.0, g.y) * 0.016);
        float ta, tf;
        uvec4 who = lifeMask(look);
        vec4 a = animals(who, look, sunDir, sea, time, pixel, ta);
        vec4 f = vec4(0.0);
        if (SKY_LIFE > 1) f = schools((who.z >> 15) | (who.w << 9), look, sea, time, pixel, a.a > 0.5 ? ta : 1e9, tf);
        body = max(a.a, f.a);
        if (a.a > 0.0) { float way1 = max(ta - t0, 0.0); col = mix(col, a.rgb * exp(-way1 * sea.fall * 0.55) + inWater(sea, way1 * 0.40, light), a.a); }
        if (f.a > 0.0) { float way1 = max(tf - t0, 0.0); col = mix(col, f.rgb * exp(-way1 * sea.fall * 0.55) + inWater(sea, way1 * 0.40, light), f.a * 0.9); }
        col = jellies((who.z >> 6) & 511u, col, look, sunDir, sea, a.a > 0.5 ? ta : 1e9, t0, light, dither, pixel, body);
    }

    // Beams of sunlight: samples along the ray, each followed up to the surface.
    float beams = 0.0, reach = min(OCEAN_DEEP / dir.y, 1500.0);
    vec2 slope = sunDir.xz / max(sunDir.y, 0.22);
    for (int i = 0; i < 7; i++) {
        float s = (float(i) + dither) / 7.0;
        float y = dir.y * reach * s;
        vec2 q = p0 + dir.xz * reach * s + slope * (OCEAN_DEEP - y);
        float n = cloudNoise(vec3(q / 1050.0, 0.70 + time * 0.006)).r * 0.6 + cloudNoise(vec3(q / 390.0, 0.15 + time * 0.010)).r * 0.4;
        beams += smoothstep(0.50, 0.72, n) * exp(-(OCEAN_DEEP - y) / 700.0) * exp(-reach * s / 1100.0);
    }
    col += mix(sea.bright, sea.sun, 0.45 * pow(mu0, 2.0)) * (1.0 - 0.55 * body) * beams / 7.0 * (0.10 + 2.6 * pow(mu0, 4.0) * mix(0.30, 1.0, moodWeights().z)) * LIGHT_SHAFTS * smoothstep(-0.02, 0.2, sunDir.y);

    // The underside mirrors what lies below: pale air towards the horizon, and here and there curled streaks of green land.
    float up = saturate(dir.y + dot(g, normalize(dir.xz + 1e-5)) * 0.35);
    float fres = 0.02 + 0.55 * pow(1.0 - up, 5.0);
    col = mix(col, (skyIrradianceSide() * vec3(0.10, 0.17, 0.20) + air * 0.25), saturate(fres) * (1.0 - body));
    vec2 pl = p0 + g * 420.0;
    float land = cloudNoise(vec3(pl / 2600.0, 0.33)).r, kind = cloudNoise(vec3(pl / 800.0, 0.77)).r;
    vec3 ground = mix(vec3(0.020, 0.170, 0.060), vec3(0.110, 0.200, 0.060), smoothstep(0.55, 0.70, kind)) * (0.35 + 1.1 * kind) * (sunlight() * 0.13 * mix(0.35, 1.0, moodWeights().z) + skyIrradianceUp() * 0.22);
    float curl = smoothstep(-1.2, 0.9, sin(dot(g, vec2(9.0, 7.0)) + kind * 6.0));
    col = mix(col, ground, smoothstep(0.55, 0.68, land) * curl * 0.38 * (1.0 - body) * smoothstep(0.15, 0.45, dir.y));
    // Glints on the ripples.
    float glint = pow(saturate(dot(normalize(vec3(g.x, 0.22, g.y)), normalize(vec3(sunDir.x, 0.5, sunDir.z) + dir * 0.2))), 24.0);
    col += (sea.sun * 0.5 + sea.bright * 0.5) * glint * 0.12 * keep * (1.0 - 0.7 * body);

    // Towards the horizon the water thins out into bright air.
    return mix(air, col, cover);
}

#endif
