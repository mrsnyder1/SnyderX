// SnyderX - everything alive that shines in the dark: flowers, mushrooms, mooshrooms, fish, corals, and the sea floor.
#ifndef BIOGLOW_GLSL
#define BIOGLOW_GLSL
#include "/lib/common.glsl"

bool isBloom(int id) { return id == ID_FLOWER || id == ID_TALL_FLOWER; }
bool isLiving(int id) { return id == ID_FLOWER || id == ID_TALL_FLOWER || (id >= ID_MUSHROOM && id <= ID_CORAL_BLOCK) || id == ID_MOOSHROOM || id == ID_FISH; }
vec3 rainbow(float h) { vec3 c = 0.5 + 0.5 * cos(TAU * (h + vec3(0.0, 0.67, 0.33))); return c * c; }

// The colour something glows in: its own, made pure; whatever is white or grey borrows a hue that drifts over the land.
vec3 livingTint(int id, vec3 c, vec3 wp) {
    float hi = maxOf(c), sat = (hi - minOf(c)) / max(hi, 0.02);
    vec3 own = pow(c / max(hi, 0.02), vec3(2.2));
    float hue = valueNoise3(wp * vec3(0.23, 0.10, 0.23) + 11.0) * 2.2;
    if (id == ID_FISH) hue = valueNoise3(wp * 0.32) * 1.8 + 0.35;
    if (id == ID_MOOSHROOM) hue = wp.y * 0.35 + valueNoise3(wp * 0.7) * 1.2;
    float keep = smoothstep(0.25, 0.65, sat) * (id == ID_FISH ? 0.35 : id == ID_MOOSHROOM ? 0.90 : 0.85);
    return mix(rainbow(hue), own, keep);
}
// dark: 0 in full daylight, 1 at night or in a cave.
vec3 livingGlow(int id, vec3 c, vec3 wp, float dark, float time) {
    float hi = maxOf(c);
    float part = 1.0;
    // Stems and leaves stay dark, petals and caps shine.
    if (id == ID_FLOWER || id == ID_TALL_FLOWER) part = 1.0 - smoothstep(-0.01, 0.07, c.g - max(c.r, c.b));
    // Whole blocks breathe in one slow wave: on their faces floor(wp) falls on either side of the edge at random, which flickers.
    bool block = id == ID_SHROOM_BLOCK || id == ID_CORAL_BLOCK;
    float pulse = block ? 0.88 + 0.12 * sin(time * 0.7 + dot(wp, vec3(0.13, 0.09, 0.17))) : 0.80 + 0.20 * sin(time * 1.1 + dot(floor(wp), vec3(1.7, 0.9, 2.3)));
    float power = id == ID_FISH ? 1.5 : id == ID_MOOSHROOM ? 0.85 : id == ID_SHROOM_BLOCK || id == ID_CORAL_BLOCK ? 0.40 : 1.15;
    // A mooshroom keeps its red coat, faintly lit; its pale patches and the dots on its mushrooms carry the colours.
    if (id == ID_MOOSHROOM) power = mix(1.7, 0.55, smoothstep(0.25, 0.65, (hi - minOf(c)) / max(hi, 0.02)));
    return livingTint(id, c, wp) * ((id == ID_FISH ? 0.05 : 0.12) + 1.1 * hi * hi) * part * pulse * power * dark * LIVING_GLOW * (isBloom(id) ? FLOWER_GLOW : 1.0);
}

// ---- The sea floor: anemones of glowing threads, each with a bright bead at its tip ----
// They grow in colonies with bare ground between them; every one has its own size, place, shape and colour.
// Each one is rooted in its own block, so none is cut where the ground has a step.
// wp, pp: world and player space position; ax, ay: axes of the surface; N: its normal; V: towards the eye.
#ifdef VOXEL_SAMPLER
vec3 anemones(vec3 wp, vec3 pp, vec3 ax, vec3 ay, vec3 N, vec3 toEye, float dist, float seed, float dither, float time) {
    vec2 uv = vec2(dot(wp, ax), dot(wp, ay));
    vec3 V = vec3(dot(toEye, ax), dot(toEye, ay), dot(toEye, N));
    float wide = 1.0 / (1.0 + sq(dist / 13.0));          // far away the threads melt into sparks instead of vanishing
    vec3 sum = vec3(0.0);
    vec2 lean = V.xy / max(V.z, 0.22);
    const int SHELLS = 11;
    // Where colonies grow: large quiet areas, and a few dense gardens. Each region leans to a colour of its own.
    float region = valueNoise(uv * 0.075 + seed * 1.7), local = valueNoise(uv * 0.31 + seed + 60.0);
    float colony = smoothstep(0.42, 0.68, region * 0.55 + local * 0.45);
    float wall = N.y > 0.5 ? 1.0 : 0.45;                 // fewer on steps and walls: there they draw the grid of the blocks
    float hueAt = valueNoise(uv * 0.055 + seed * 0.9 + 140.0);
    for (int layer = 0; layer < 2; layer++) {
        float size = layer == 0 ? 1.0 : 0.5, tall = size * 0.55;
        for (int i = 0; i < SHELLS; i++) {
            float h = (float(i) + dither) / float(SHELLS);
            vec2 q = (uv + lean * h * tall) / size, cell = floor(q);
            vec4 r = vec4(hash22(cell + seed + float(layer) * 47.0), hash22(cell + seed + 31.0));
            vec4 s = vec4(hash22(cell + seed + 11.0 + float(layer) * 29.0), hash22(cell + seed + 73.0));
            if (r.x > (0.025 + 0.46 * colony) * wall) continue;
            vec2 toBase = (cell + 0.5) * size - uv;
            ivec3 root = ivec3(floor(playerToVoxel(pp + ax * toBase.x + ay * toBase.y - N * 0.5)));
            if (inVolume(root) && (!voxelSolid(readVoxel(root)) || voxelSolid(readVoxel(root + ivec3(round(N)))))) continue;
            // Small ones may stand anywhere in their cell, large ones need its middle.
            float big = mix(0.48, 1.0, s.x), room = 0.5 - 0.36 * big;
            vec2 d = (q - cell - 0.5 - (r.zw - 0.5) * 2.0 * room) / big;
            h /= mix(0.55, 1.0, s.y);                                        // some stay low, some reach up
            if (h > 1.25) continue;
            d -= vec2(sin(time * 0.9 + r.y * TAU + h * 1.6), cos(time * 0.7 + r.z * TAU + h * 1.3)) * 0.04 * h;
            float rho = length(d), grown = 0.60 + 0.40 * s.z, n = s.w < 0.30 ? 3.0 + floor(r.y * 3.0) : s.w < 0.75 ? 6.0 + floor(r.y * 6.0) : 13.0 + floor(r.y * 6.0), a = atan(d.y, d.x) / TAU * n + r.w * 7.0;
            float k = floor(a), kh = hash12(cell + k + 5.0);
            float len = 0.55 + 0.45 * kh;                                    // threads of different length
            float bend = (0.03 + mix(0.10, 0.26, s.y) * pow(h / len, mix(0.8, 2.4, s.z))) * (0.55 + 0.6 * kh) * grown;
            len *= grown;
            float edge = smoothstep(0.35, 0.22, rho);                        // nothing may reach the border of its cell
            float across = (fract(a) - 0.5) / n * TAU * rho;
            float dd = (sq(across) + sq(rho - bend)) * big;               // the threads of small ones are not thinner
            float thread = h < len ? exp(-dd * 17000.0 * wide) * (0.4 + 0.6 * h) : 0.0;
            float bead = exp(-dd * 6000.0 * wide - sq((h - len) * 9.0)) * 5.0;
            float heart = (exp(-rho * rho * 150.0 - h * 4.5) * 0.45 + exp(-rho * rho * 32.0 - h * 7.0) * 0.11) * (0.4 + 0.6 * r.y);
            float hue = hueAt + (s.z - 0.5) * 0.42;
            vec3 green = mix(vec3(0.04, 1.00, 0.46), vec3(0.05, 0.58, 1.00), smoothstep(0.42, 0.55, hue));
            green = mix(green, vec3(0.44, 0.24, 1.00), smoothstep(0.58, 0.68, hue));
            green = mix(green, vec3(1.00, 0.20, 0.55), smoothstep(0.74, 0.84, hue));
            float life = (0.65 + 0.35 * sin(time * (0.5 + r.z) + s.w * 40.0)) * mix(0.40, 1.35, r.y);
            bead *= mix(0.35, 1.2, s.y);
            sum += (green * (thread * 0.85 + bead) + mix(green, vec3(0.45, 1.0, 0.95), 0.35) * heart) * life * edge * (layer == 0 ? 1.0 : 0.75);
        }
    }
    return sum / float(SHELLS) * 6.0;
}
#endif

// Lights drifting through the water, the nearest with fine rays like stars.
vec3 plankton(vec3 ro, vec3 dir, float maxDist, float time) {
    vec3 sum = vec3(0.0);
    vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.001))), up = cross(side, dir);
    float t = 1.1;
    for (int i = 0; i < 11; i++) {
        float size = 0.75 + t * 0.11;
        vec3 drift = vec3(sin(time * 0.17 + float(i)), time * 0.035 + 0.3 * sin(time * 0.2 + float(i) * 2.0), cos(time * 0.13 + float(i) * 1.7)) * 0.5;
        vec3 p = ro + dir * t, q = (p + drift) / size, cell = floor(q);
        float h = hash13(cell + float(i) * 23.0);
        if (h < 0.17) {
            vec3 o = vec3(hash13(cell + 1.7), hash13(cell + 4.9), hash13(cell + 8.3)) * 0.6 + 0.2, c = (cell + o) * size - drift - ro;
            float along = dot(c, dir);
            if (along > 0.5 && along < maxDist) {
                vec3 off = (c - dir * along) / along;
                float r = 0.0011 + 0.0026 * pow(o.x, 3.0) + 0.0012 / along, d2 = dot(off, off) / (r * r);
                float x = abs(dot(off, side)) / r, y = abs(dot(off, up)) / r;
                float star = h < 0.025 ? exp(-x * 0.42 - y * 5.0) + exp(-y * 0.42 - x * 5.0) : 0.0;
                float tw = 0.45 + 0.55 * sin(time * (0.6 + 1.6 * o.y) + o.z * 50.0);
                vec3 col = mix(vec3(0.10, 1.00, 0.62), vec3(0.45, 0.95, 1.00), o.z);
                sum += col * (exp(-d2) * 1.5 + 0.10 / (1.0 + d2) + star * 0.9) * max(tw, 0.0) * smoothstep(0.5, 1.5, along) * exp(-along * 0.045);
            }
        }
        t *= 1.36;
    }
    return sum;
}
#endif
