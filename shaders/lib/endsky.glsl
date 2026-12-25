// SnyderX - the sky of the End: stars gliding down long curved streams from one spiral galaxy overhead into another below,
// over a glow that slowly changes colour.
#ifndef ENDSKY_GLSL
#define ENDSKY_GLSL
#include "/lib/common.glsl"

// The colours in turn: emerald, gold, rose, violet, sapphire, turquoise. The phase runs from 0 to 6 and rests a while on each.
float endPhase(float time) {
#if END_COLOR == 0
    float t = mod(time * 6.0 / float(END_CYCLE), 6.0);
    return floor(t) + smoothstep(0.30, 1.0, fract(t));
#elif END_COLOR == 6
    float t = mod(time * 12.0 / float(END_CYCLE), 12.0);
    return smoothstep(1.2, 4.6, t) * (1.0 - smoothstep(5.8, 8.6, t));      // emerald to gold and back
#else
    return float(END_COLOR - 1);
#endif
}
vec3 endMix(vec3 c[6], float p) { p = mod(p, 6.0); int i = int(p); return mix(c[i], c[(i + 1) % 6], fract(p)); }
// The glow behind the stars. The land is lit by the same colour (prepare.csh).
vec3 endGlow(float p) {
    return endMix(vec3[6](vec3(0.004, 0.150, 0.062), vec3(0.215, 0.110, 0.024), vec3(0.270, 0.034, 0.062),
                          vec3(0.120, 0.026, 0.270), vec3(0.010, 0.060, 0.310), vec3(0.004, 0.135, 0.175)), p);
}
vec3 endCool(float p) {
    return endMix(vec3[6](vec3(0.26, 0.66, 1.00), vec3(0.82, 0.70, 0.98), vec3(1.00, 0.62, 0.86),
                          vec3(0.45, 0.70, 1.00), vec3(0.30, 0.95, 1.00), vec3(0.62, 0.74, 1.00)), p);
}
vec3 endWarm(float p) {
    return endMix(vec3[6](vec3(1.00, 0.60, 0.26), vec3(1.00, 0.56, 0.24), vec3(1.00, 0.70, 0.28),
                          vec3(1.00, 0.42, 0.72), vec3(0.90, 0.50, 1.00), vec3(1.00, 0.58, 0.50)), p);
}

// Noise that closes around the circle: x runs over n cells.
float ringNoise(float x, float y, float n) {
    vec2 i = floor(vec2(x, y)), f = vec2(x, y) - i; f = f * f * (3.0 - 2.0 * f);
    float x0 = mod(i.x, n), x1 = mod(i.x + 1.0, n);
    return mix(mix(hash12(vec2(x0, i.y)), hash12(vec2(x1, i.y)), f.x), mix(hash12(vec2(x0, i.y + 1.0)), hash12(vec2(x1, i.y + 1.0)), f.x), f.y);
}

// One layer of beads. a: position around (0..1), th: angle from the source, s: sin(th), n: lanes, h: spacing along a lane.
vec3 beads(float a, float th, float s, float n, float h, float speed, float size, float fill, float ribbon, float warm, float time, float halo, float slope, vec3 cool, vec3 gold) {
    float lane = floor(a * n), fx = fract(a * n);
    float r = hash12(vec2(lane, n));
    float y = (th - time * speed * (0.75 + 0.5 * r)) / h + r * 37.0;
    float j = floor(y), fy = y - j;
    j = mod(j, 2048.0);
    vec2 q = hash22(vec2(lane + 3.0, j + n));
    float k = hash12(vec2(j + 11.0, lane + n * 0.5));
    if (k > fill * (0.10 + 1.5 * ribbon)) return vec3(0.0);
    float width = TAU * s / n;                                             // true width of the lane on the sky
    vec2 d = vec2((fx - mix(0.5, q.x, 0.45)) * width, (fy - 0.25 - 0.5 * q.y) * h);
    d.x -= slope * s * d.y;                                                // keeps stars round where the streams lean
    float bright = 0.35 + 1.65 * pow(q.y, 4.0);
    float rad = size * (0.75 + 0.5 * q.x) * min(1.0, s * 1.6);
    float dd = dot(d, d) / (rad * rad);
    float edge = saturate(1.0 - 2.0 * abs(fx - 0.5)) * saturate(1.0 - 2.0 * abs(fy - 0.5));      // no glow is cut off at a cell border
    float v = exp(-dd) + halo * edge / (1.0 + dd * 0.35);
    v *= bright * (0.70 + 0.30 * sin(time * (1.5 + 3.0 * q.x) + k * 900.0));
    vec3 tint = mix(cool, gold, smoothstep(0.42, 0.58, warm * 0.75 + q.x * 0.25));
    return mix(tint, vec3(1.0), 0.55 * exp(-dd * 1.6)) * v;                // white hot in the middle
}

// The spiral galaxy where all streams begin (up = 1) or end (up = -1). Drawn in rings that shrink with the distance to
// the middle, so nothing is squeezed there. a: spiral position around (0..1), s: distance from the middle.
vec3 galaxy(float a, float s, float up, float time, vec3 cool, vec3 warm, vec3 glow) {
    float L = log(s) / TAU, flow = up * time * 0.012;
    float arms = pow(0.5 + 0.5 * cos(a * TAU * 2.0), 1.6), arms2 = pow(0.5 + 0.5 * cos(a * TAU * 2.0 + 2.6), 3.0);
    float d1 = ringNoise(a * 14.0, (L - flow) * 14.0, 14.0), d2 = ringNoise(a * 40.0 + 0.3, (L - flow) * 40.0 + 9.0, 40.0), d3 = ringNoise(a * 110.0, (L - flow) * 110.0 + 5.0, 110.0);
    float dust = d1 * 0.5 + d2 * 0.32 + d3 * 0.18;
    float body = smoothstep(0.66, 0.10, s), inner = smoothstep(0.02, 0.10, s);
    float cloud = arms * smoothstep(0.25, 0.75, dust) + arms2 * 0.45 * smoothstep(0.35, 0.8, dust);
    vec3 tint = mix(warm, cool, saturate(s * 3.2 + (d2 - 0.5) * 0.9));
    vec3 c = (tint * cloud * 0.62 + glow * arms * 0.9) * body * exp(-s * 2.2);
    for (int i = 0; i < 3; i++) {
        float n = i == 0 ? 70.0 : i == 1 ? 130.0 : 240.0;
        vec2 q = vec2(a * n, (L - flow * (1.0 + 0.25 * float(i))) * n), cell = floor(q);
        cell.x = mod(cell.x, n);
        vec2 h = hash22(cell + n), r = hash22(cell.yx + n * 2.0 + 5.0);
        if (h.x > 0.10 + 0.75 * arms * dust) continue;
        float d = length(fract(q) - 0.3 - 0.4 * r);
        float rad = 0.07 + 0.10 * h.y * h.y;
        c += mix(mix(cool, warm, step(0.55, r.x)), vec3(1.0), 0.45) * (exp(-d * d / (rad * rad)) + 0.10 * smoothstep(0.3, 0.0, d))
           * (0.5 + 2.2 * pow(h.y, 3.0)) * (0.7 + 0.3 * sin(time * (1.0 + 3.0 * r.y) + h.x * 90.0)) * body * inner * STARS;
    }
    vec3 heart = mix(warm, vec3(1.0, 0.96, 0.90), 0.65);
    return c + heart * (exp(-s * s * 420.0) * 1.5 + exp(-s * 15.0) * 0.55) + tint * exp(-s * 6.0) * 0.10;
}

vec3 endStreams(vec3 dir, float time) {
    float phase = endPhase(time);
    time *= END_FLOW;
    // Everything flows out of a point high in the sky and bends to one side on its way down.
    const vec3 A = normalize(vec3(0.13, 1.0, -0.08)), X = normalize(cross(A, vec3(0.0, 0.0, 1.0))), Z = cross(X, A);
    float c = clamp(dot(dir, A), -1.0, 1.0), th = acos(c), s = sqrt(max(1.0 - c * c, 1e-5));
    float az = atan(dot(dir, Z), dot(dir, X));
    float bend = 0.19 * pow(th / 1.57, 3.0) + 0.055 * sin(az * 2.0 + th * 2.4) + 0.018 * sin(az * 5.0 - th * 4.0);
    float slope = 0.57 / 1.57 * sq(th / 1.57) + 0.132 * cos(az * 2.0 + th * 2.4) - 0.072 * cos(az * 5.0 - th * 4.0);
    // Near the top and the bottom the streams wind up into a spiral.
    const float WIND = 1.35, K2 = 0.36;
    bend += WIND * 0.5 * log(1.0 + K2 / (s * s));
    slope -= WIND * K2 * c / (s * (s * s + K2));
    float a = fract((az + bend) / TAU + 4.0);

    // Ribbons: where the stars gather.
    float fall = time * 0.040;
    float wide = ringNoise(a * 84.0, (th - fall) * 1.7, 84.0), fine = ringNoise(a * 270.0, (th - fall) * 2.6 + 7.0, 270.0);
    float ribbon = smoothstep(0.39, 0.80, wide * 0.55 + fine * 0.45);
    float warm = ringNoise(a * 110.0, (th - fall) * 1.9 + 31.0, 110.0);
    vec3 cool = endCool(phase), amber = endWarm(phase);

    // The glow behind: deeper overhead, bright mist at the horizon, darker folds between the ribbons.
    float low = exp(-abs(dir.y) * 3.2);
#if END_COLOR == 0
    vec3 glow = endGlow(phase + 0.9 * (ringNoise((az / TAU + 0.5) * 3.0, th * 1.3 + time * 0.03, 3.0) - 0.5) + 6.0);     // neighbouring colours meet in the sky
#else
    vec3 glow = endGlow(phase);
#endif
    vec3 col = glow * (0.60 + 0.75 * low) * (0.62 + 0.75 * ringNoise(a * 16.0, (th - fall * 0.5) * 1.1 + 3.0, 16.0));
    col += (glow * 0.80 + 0.012) * low * low;

    // Silk: thin threads of light along the streams.
    float t1 = ringNoise(a * 900.0, (th - fall) * 1.6, 900.0), t2 = ringNoise(a * 380.0, (th - fall) * 1.2 + 5.0, 380.0);
    float silk = pow(t1, 5.0) * 0.55 + pow(t2, 4.0) * 0.65;
    vec3 tint = mix(mix(cool, amber, smoothstep(0.45, 0.62, warm)), vec3(0.80, 0.82, 1.00), 0.30);
    float apex = smoothstep(0.14, 0.58, s);                                  // the threads give way to the galaxy
    col += tint * (silk * (0.08 + 1.2 * ribbon) * 0.75 + ribbon * ribbon * 0.24) * apex;

    vec3 stars = beads(a, th, s, 1100.0, 0.0080, 0.036, 0.00125, 0.60, ribbon, warm, time, 0.00, slope, cool, amber) * 1.7
               + beads(a, th, s, 520.0, 0.0165, 0.044, 0.00210, 0.46, ribbon, warm, time, 0.07, slope, cool, amber) * 2.8
               + beads(a, th, s, 150.0, 0.0600, 0.030, 0.00360, 0.22, ribbon * 0.7 + 0.12, warm, time, 0.20, slope, cool, amber) * 4.5;
    col += stars * apex * STARS;
    col *= mix(0.55, 1.0, smoothstep(-0.75, 0.0, dir.y));                    // the void below stays deeper
    if (s < 0.68) col = col * mix(0.45, 1.0, smoothstep(0.05, 0.6, s)) + galaxy(a, s, sign(c), time, cool, amber, glow);
    return col;
}
#endif
