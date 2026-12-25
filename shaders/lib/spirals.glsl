// SnyderX - a sky of spiral galaxies: tilted, glowing whirls strung together by ribbons of coloured stars.
#ifndef SPIRALS_GLSL
#define SPIRALS_GLSL

// Blue, violet, rose, red and gold: the colours of the single stars.
vec3 gemColor(float h) {
    vec3 c = mix(vec3(0.10, 0.34, 1.30), vec3(0.42, 0.20, 1.30), smoothstep(0.30, 0.45, h));
    c = mix(c, vec3(1.15, 0.24, 0.72), smoothstep(0.52, 0.64, h));
    c = mix(c, vec3(1.25, 0.16, 0.14), smoothstep(0.74, 0.80, h));
    return mix(c, vec3(1.25, 0.66, 0.28), smoothstep(0.87, 0.92, h));
}

// Larger coloured stars with a halo.
vec3 gemStars(vec3 p, float n, float chance, float time) {
    vec3 q = p * n, cell = floor(q);
    float h = hash13(cell + 71.0);
    if (h > chance) return vec3(0.0);
    vec3 o = vec3(hash13(cell + 1.7), hash13(cell + 8.3), hash13(cell + 4.9));
    float d = length(q - normalize(cell + 0.35 + 0.3 * o) * n);
    float fade = smoothstep(0.34, 0.05, d);
    float b = 0.35 + 0.65 * h / chance;
    vec3 tint = gemColor(o.x);
    return (tint * (exp(-d * 17.0) * 0.55 + exp(-sq(d / 0.034)) * 1.6) + exp(-sq(d / 0.020)) * 1.3) * fade * b * (0.85 + 0.15 * sin(time * (0.7 + o.y) + o.z * 40.0));
}

// One galaxy. at: its middle, size: radius in radians, flat: how far it is tilted (1 = seen from above).
vec3 spiral(vec3 c, vec3 at, float size, float flat_, float roll, float hue, float time) {
    if (dot(c, at) < cos(size * 1.25)) return vec3(0.0);
    vec3 t = normalize(cross(at, vec3(1.0, 0.0, 0.0))), b = cross(at, t);
    vec2 s = vec2(dot(c, t), dot(c, b)) / size;                       // seen from here
    s = mat2(cos(roll), sin(roll), -sin(roll), cos(roll)) * s;
    vec2 p = vec2(s.x, s.y / flat_);                                  // in the plane of the disc
    float r = length(p);
    float bulge = exp(-dot(s, s) * 190.0) * 1.9 + exp(-sq(length(vec2(s.x, s.y / mix(flat_, 1.0, 0.35))) / 0.135)) * 0.85;
    vec3 col = vec3(1.0, 0.80, 0.78) * bulge;
    if (r > 1.25) return col;
    float turn = atan(p.y, p.x) + time * 0.006;
    float rough = valueNoise(p * 5.0 + hue * 40.0) - 0.5;
    float wind = turn * 2.0 + 7.2 * log(r + 0.06) + rough * 1.1;
    float wave = 0.5 + 0.5 * cos(wind);
    float fine = 0.5 + 0.5 * cos(wind * 2.0 + 1.3 + rough * 4.0);
    float grain = valueNoise(p * 13.0 + 7.0) * 0.6 + valueNoise(p * 31.0) * 0.4;
    float disc = exp(-r * 2.5) * smoothstep(1.2, 0.55, r);
    // Wisps that follow the winding of the arms.
    vec2 w = vec2(cos(wind * 0.5), sin(wind * 0.5));
    float wisp = valueNoise3(vec3(w * 4.5, r * 3.0 + hue * 9.0)) * 0.5 + valueNoise3(vec3(w * 11.0, r * 6.0)) * 0.3 + valueNoise3(vec3(w * 25.0, r * 11.0)) * 0.2;
    wisp = smoothstep(0.30, 0.72, wisp);
    float arm = (pow(wave, 2.2) * 0.85 + 0.40 * pow(fine, 3.0)) * (0.15 + 1.25 * wisp) * (0.6 + 0.8 * grain);
    // White and peach inside, rose further out, then violet and blue.
    vec3 tint = mix(vec3(1.0, 0.60, 0.42), vec3(0.88, 0.30, 0.56), smoothstep(0.14, 0.38, r));
    tint = mix(tint, mix(vec3(0.34, 0.20, 1.05), vec3(0.62, 0.22, 0.95), hue), smoothstep(0.30, 0.52, r + rough * 0.2));
    tint = mix(tint, vec3(0.10, 0.26, 0.95), smoothstep(0.46, 0.80, r + rough * 0.4));
    col += tint * disc * (arm * 2.3 + 0.16);
    // Dark lanes along the inside of the arms.
    float lane = pow(0.5 + 0.5 * cos(wind + 1.9), 6.0) * smoothstep(0.10, 0.25, r) * smoothstep(0.9, 0.5, r);
    col *= 1.0 - 0.75 * lane * smoothstep(0.3, 0.7, grain);
    // Knots of coloured stars in the arms.
    for (int i = 0; i < 2; i++) {
        float n = i == 0 ? 17.0 : 34.0;
        vec2 g = s * n * (size / 0.30), id = floor(g);
        vec2 o = hash22(id + hue * 91.0 + float(i) * 37.0);
        float h = hash12(id + 5.0 + hue * 53.0);
        float d = length(g - id - 0.25 - 0.5 * o);
        float here = smoothstep(0.35, 0.95, wave * 0.8 + 0.3 * fine) * smoothstep(0.12, 0.28, r) * smoothstep(1.15, 0.6, r);
        col += (gemColor(h) * exp(-d * 8.0) * 1.15 + exp(-sq(d / 0.075)) * 0.9) * smoothstep(0.25, 0.10, d) * step(0.35, o.x) * here;
    }
    return col;
}

// A ribbon of stars that runs once around the sky. n: the axis it circles, from: a point on it.
vec3 ribbon(vec3 c, vec3 n, vec3 from, float seed, float time) {
    float y = dot(c, n);
    if (abs(y) > 0.30) return vec3(0.0);
    float a = atan(dot(c, cross(n, from)), dot(c, from));
    float x = y - 0.130 * sin(a * 2.0 + seed) - 0.050 * sin(a * 5.0 + seed * 3.0) - 0.012 * sin(a * 13.0 + seed);
    if (abs(x) > 0.075) return vec3(0.0);
    float dense = smoothstep(0.34, 0.66, valueNoise(vec2(a * 1.9 + 20.0, seed)) * 0.7 + valueNoise(vec2(a * 7.0 + 60.0, seed)) * 0.3);
    float loose = 0.5 + 1.6 * valueNoise(vec2(a * 3.1 + 80.0, seed + 3.0));
    vec3 col = mix(vec3(0.16, 0.16, 0.70), vec3(0.55, 0.16, 0.55), valueNoise(vec2(a * 5.0 + 40.0, seed + 9.0))) * exp(-sq(x / (0.012 * loose))) * 0.10;
    for (int i = 0; i < 2; i++) {
        float count = i == 0 ? 150.0 : 460.0, wide = (i == 0 ? 0.007 : 0.022) * loose;
        float k = a / TAU * count, id = floor(k);
        vec2 h = hash22(vec2(id, seed + float(i) * 13.0));
        vec2 q = vec2((k - id - 0.3 - 0.4 * h.x) / count * TAU, x - (h.y - 0.5) * 2.0 * wide);
        float d = length(q), m = fract(h.x * 57.0 + h.y * 31.0);
        float big = (i == 0 ? 1.0 : 0.5) * (0.10 + 1.25 * m * m * m);
        float edge = smoothstep(0.5, 0.25, abs(k - id - 0.5));
        col += (gemColor(fract(h.y * 91.0)) * exp(-d * 330.0) * 1.3 + exp(-sq(d / 0.0019)) * 1.5) * big * edge * (0.8 + 0.2 * sin(time * (1.0 + h.x) + h.y * 40.0));
    }
    return col * dense;
}

// Now and then a star falls.
vec3 fallingStar(vec3 dir, float time) {
    float n = floor(time / 9.0), t = fract(time / 9.0) * 9.0;
    if (t > 1.1 || dir.y < 0.02) return vec3(0.0);
    vec2 h = hash22(vec2(n, 4.0)), g = hash22(vec2(n, 19.0));
    float az = h.x * TAU, el = 0.35 + 0.5 * h.y;
    vec3 a = vec3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
    vec3 side = normalize(cross(a, vec3(0.0, 1.0, 0.0)));
    vec3 go = normalize(side * (g.x < 0.5 ? -1.0 : 1.0) - vec3(0.0, 0.25 + 0.4 * g.y, 0.0));
    go = normalize(go - a * dot(go, a));
    float along = dot(dir, go) - t * 0.45, off = dot(dir, cross(a, go));
    if (dot(dir, a) < 0.5 || along > 0.004) return vec3(0.0);
    float tail = exp(along * 14.0) * exp(-sq(off / (0.0006 + 0.0016 * exp(along * 14.0))));
    return mix(vec3(0.55, 0.40, 1.2), vec3(1.2, 1.1, 1.1), exp(along * 40.0)) * tail * 2.2 * smoothstep(0.0, 0.1, t) * smoothstep(1.1, 0.6, t);
}

vec3 spiralSky(vec3 c, float time) {
    vec3 col = vec3(0.0);
    col += spiral(c, vec3(-0.5446, -0.1456, 0.8259), 0.540, 0.40, 0.22, 0.00, time);
    col += spiral(c, vec3(-0.7547, -0.5026, 0.4217), 0.170, 0.34, 0.20, 0.50, time);
    col += spiral(c, vec3(-0.4384, 0.6014, 0.6679), 0.210, 0.42, -0.25, 0.80, time);
    col += spiral(c, vec3(-0.5736, -0.2120, -0.7912), 0.480, 0.45, -0.30, 0.35, time);
    col += spiral(c, vec3(-0.3907, -0.8891, -0.2382), 0.180, 0.38, 0.35, 0.90, time);
    col += spiral(c, vec3(-0.8290, 0.3594, -0.4284), 0.210, 0.60, 0.50, 0.20, time);
    col += spiral(c, vec3(-0.3746, 0.8030, -0.4636), 0.320, 0.36, 0.18, 0.60, time);
    col += spiral(c, vec3(-0.8988, -0.3973, -0.1853), 0.200, 0.85, 1.10, 0.75, time);
    col += spiral(c, vec3(0.3090, 0.9303, 0.1977), 0.420, 0.42, 0.30, 0.10, time);
    col += spiral(c, vec3(0.3420, -0.9391, 0.0328), 0.420, 0.42, -0.30, 0.45, time);
    col += spiral(c, vec3(0.7431, -0.0583, 0.6666), 0.300, 0.60, 0.40, 0.70, time);
    col += spiral(c, vec3(0.7071, -0.0616, -0.7044), 0.320, 0.50, -0.50, 0.25, time);
    col += ribbon(c, vec3(-0.8350, 0.0024, -0.5502), vec3(-0.5446, -0.1456, 0.8259), 1.0, time);
    col += ribbon(c, vec3(0.7773, -0.4573, 0.4320), vec3(-0.5446, -0.1456, 0.8259), 8.3, time);
    col += ribbon(c, vec3(0.8049, 0.0335, -0.5925), vec3(-0.5736, -0.2120, -0.7912), 15.6, time);
    col += ribbon(c, vec3(0.4977, -0.8574, -0.1311), vec3(-0.7547, -0.5026, 0.4217), 22.9, time);
    return col;
}
#endif
