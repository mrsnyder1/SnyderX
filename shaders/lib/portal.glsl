// SnyderX - the End portal: a window into a deep, many-coloured whirlpool of stars. Needs VOXEL_SAMPLER, voxel.glsl, bioglow.glsl.
#ifndef PORTAL_GLSL
#define PORTAL_GLSL

// The middle of the portal this point belongs to (player space, xz), found by its ring of frames.
bool portalCentre(vec3 pp, out vec2 centre) {
    centre = vec2(0.0);
    ivec3 v = ivec3(floor(playerToVoxel(pp)));
    if (!inVolume(v)) return false;
    const ivec3 D[4] = ivec3[4](ivec3(1, 0, 0), ivec3(-1, 0, 0), ivec3(0, 0, 1), ivec3(0, 0, -1));
    ivec4 far = ivec4(0);
    for (int k = 0; k < 4; k++) {
        for (int i = 1; i <= 3 && far[k] == 0; i++) if (voxelId(readVoxel(v + D[k] * i)) == ID_PORTAL_FRAME) far[k] = i;
        if (far[k] == 0) return false;
    }
    centre = voxelToPlayer(vec3(v) + 0.5 + 0.5 * vec3(far.x - far.y, 0, far.z - far.w)).xz;
    return true;
}

// p: position on the surface, measured from the middle; v: how far the view slips sideways per unit of depth.
vec3 portalDeep(vec2 p, vec2 v, float time) {
    float vl = length(v); v *= min(1.0, 1.6 / max(vl, 1e-3));
    vec3 c = vec3(0.012, 0.004, 0.040);
    for (int i = 6; i >= 0; i--) {                                           // from the deepest layer up to the surface
        float fi = float(i), z = 0.10 + fi * 0.30;
        vec2 q = p + v * z;
        float r = length(q), turn = 1.7 * log(r + 0.22) - time * (0.16 + 0.025 * fi);
        float cs = cos(turn), sn = sin(turn);
        vec2 w = mat2(cs, sn, -sn, cs) * q;
        float arm = 0.5 + 0.5 * (w.x * w.x - w.y * w.y) / max(r * r, 1e-3) * smoothstep(0.0, 0.3, r);
        float n = valueNoise(w * 1.6 + fi * 17.0) * 0.55 + valueNoise(w * 3.9 + fi * 9.0 + 40.0) * 0.30 + valueNoise(w * 9.0 + fi * 5.0) * 0.15;
        float dens = smoothstep(0.46, 0.92, n * 0.75 + arm * 0.36);
        vec3 hue = rainbow(n * 0.55 + fi * 0.145 + r * 0.16 - time * 0.045);
        c = mix(c, hue * (0.06 + 0.62 * dens * dens), dens * 0.80);
        c += rainbow(fi * 0.21 + time * 0.03) * exp(-r * r * 5.0) * 0.02;
        // Stars between the layers.
        float st = -time * (0.16 + 0.025 * fi), cs2 = cos(st), sn2 = sin(st);         // turning, but not twisted: they stay round
        vec2 sq2 = mat2(cs2, sn2, -sn2, cs2) * q * (4.5 + fi * 1.3), cell = floor(sq2), h = hash22(cell + fi * 31.0);
        if (h.x < 0.30) {
            float d = length(sq2 - cell - 0.25 - 0.5 * hash22(cell + 77.0 + fi));
            float rad = 0.05 + 0.10 * h.y * h.y;
            c += mix(rainbow(h.y * 5.0), vec3(1.0), 0.6) * (exp(-d * d / (rad * rad)) * 2.4 + 0.12 * smoothstep(0.25, 0.0, d)) * (0.55 + 0.45 * sin(time * (1.5 + 3.0 * h.y) + h.x * 80.0));
        }
        if (i == 4) c += vec3(1.0, 0.86, 0.96) * (exp(-r * r * 14.0) * 0.9 + exp(-r * 4.5) * 0.16);       // the light at its heart
    }
    return c;
}

vec3 endPortal(vec3 pp, vec3 wp, vec3 dir, vec3 N, float time) {
    vec3 an = abs(N);
    vec3 ax = an.x > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), ay = an.y > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
    vec2 c, p, v = vec2(dot(dir, ax), dot(dir, ay)) / max(abs(dot(dir, N)), 0.12);
    float rim = 0.0;
    if (an.y > 0.6 && portalCentre(pp - vec3(0.0, 0.05, 0.0), c)) {
        p = pp.xz - c;
        rim = exp(-max(1.5 - maxOf(vec3(abs(p), 0.0)), 0.0) * 8.0);
    } else if (an.y > 0.6 && endDim > 0.5 && maxOf(vec3(abs(wp.xz), 0.0)) < 6.0) p = (wp.xz - 0.5) * 0.7;      // the way home, always at the middle of the End
    else { vec3 m = wp - floor(wp - N * 0.5) - 0.5; p = vec2(dot(m, ax), dot(m, ay)) * 2.0; }                  // gateways
    vec3 col = portalDeep(p, v, time);
    return col * 0.42 + rainbow(atan(p.y, p.x) / TAU + time * 0.10) * rim * 0.40;
}
#endif
