// SnyderX - volumetric clouds, lit like a painting. Two layers: towering cumulus high above, and a sea of clouds that
// starts where the land ends (or, as an option, close by, filling the valleys below a mountain). The light that reaches a point inside
// a cloud is not turned into a physical brightness but into a position on a colour ramp: blue shade, coral or cobalt in
// the half light, gold or white in full light. That ramp is what makes them look painted.
#ifndef CLOUDS_GLSL
#define CLOUDS_GLSL

#include "/lib/sky.glsl"

uniform sampler3D cloudnoise_sampler;
uniform float far;
float seaHold = 0.0;                    // the sea of clouds starts no nearer than this

const float CU_BASE = 330.0, CU_TOP = 980.0;
float cloudSummer = 0.0;                                       // summer(), looked up once per ray
float cloudEdge = 0.0;                                         // where cumulus begins to grow, looked up once per ray (cloudWeather)
float cuTop() { return CU_TOP + (DAY_SKY == 1 ? 0.0 : 480.0) * cloudSummer; }         // summer towers grow much taller
const float SEA_LOW = 30.0, SEA_TOP = 142.0;
const float CLOUD_FAR = 11000.0;

vec4 cloudNoise(vec3 p) { return textureLod(cloudnoise_sampler, fract(p) * (127.0 / 128.0) + 0.5 / 128.0, 0.0); }

// ---- Cumulus ----
// How much cloud grows over a place (0 clear, 1 the middle of a tower).
float cumulusCover(vec2 xz) {
    float big = cloudNoise(vec3(xz / 9200.0, 0.37)).r;
    float small = cloudNoise(vec3(xz / 3300.0 + 0.4, 0.71)).r;
    float c = big * 0.62 + small * 0.38;
    return smoothstep(cloudEdge, cloudEdge + 0.13, c);
}
void cloudWeather() {
    cloudSummer = summer();
    vec4 w = moodWeights();
    cloudEdge = mix(0.74, 0.54, CLOUD_COVER) - 0.12 * w.w + 0.075 * texelFetch(mood_sampler, ivec2(M_SUN, 0), 0).a * w.x * (1.0 - w.w);        // clouds part for the northern lights
    if (NIGHT_SKY >= 1) cloudEdge += 0.035 * w.x * (1.0 - w.w);      // room for the galaxy
    if (DAY_SKY == 1) cloudEdge += 0.060 * (1.0 - w.x) * (1.0 - w.w);      // room for the ocean
    cloudEdge += 0.025 * cloudSummer;                          // more open blue between the towers
}
// What all heights over a place have in common: how much cloud grows there, and how high it reaches.
vec2 cumulusColumn(vec2 xz) {
    float cover = cumulusCover(xz);
    if (cover < 0.01) return vec2(0.0);
    // Round shoulders instead of spikes, and heads of different height.
    float tall = smoothstep(0.35, 0.75, cloudNoise(vec3(xz / 5100.0 + 0.6, 0.19)).g);
    return vec2(cover, mix(0.10, mix(0.38, 1.0, tall), 1.0 - pow(1.0 - cover, 2.4)));
}
float cumulusCoarse(vec3 p, bool fresh, inout vec2 column, out float h) {
    h = (p.y - CU_BASE) / (cuTop() - CU_BASE);
    if (h < 0.0 || h > 1.0) return -1.0;
    if (fresh) column = cumulusColumn(p.xz);
    float cover = column.x;
    if (cover < 0.01) return -1.0;
    float x = h / column.y;
    // Flat base, swelling body, domed crown.
    float profile = smoothstep(0.0, 0.05, h) * sqrt(max(1.0 - x * x, 0.0)) * mix(0.72, 1.0, smoothstep(0.0, 0.35, x));
    float most = cover * 0.35 + profile * 0.75 - 0.42;
    if (most < -0.26) return most;                         // too thin to become cloud, whatever the noise says
    float shape = cloudNoise(p * vec3(1.0, 1.15, 1.0) / 1150.0).r;
    return most - (1.0 - shape) * 0.85;
}
float cumulusDetail(vec3 p, float d, float h, float t) {
    vec4 n = cloudNoise(p / 620.0);
    float lump = (1.0 - n.g) * 0.30 + (1.0 - n.b) * 0.16;
    if (t < 5200.0) { vec4 m = cloudNoise(p / 171.0 + 0.3); lump += (1.0 - m.b) * 0.12 + (1.0 - m.a) * 0.08 * smoothstep(3200.0, 900.0, t); }
    else lump += 0.09;
    return d + 0.27 - lump;
}

// ---- Sea of clouds ----
float seaMask(float dist, float camY) {
#if CLOUD_SEA == 0
    return 0.0;
#else
#if CLOUD_SEA == 2
    float start = mix(120.0, 38.0, smoothstep(112.0, 150.0, camY));
#else
    float start = max(max(far * 0.95, 150.0), seaHold);      // only where the land ends, however high you fly
#endif
    #if CLOUD_SEA == 2
    return smoothstep(start, start * 1.6 + 60.0, dist);
#else
    return smoothstep(start, start * 3.2 + 200.0, dist);      // a gentle shore of mist, not a wall
#endif
#endif
}
// How far out that sea begins.
float seaBegin(float camY) {
#if CLOUD_SEA == 2
    return mix(120.0, 38.0, smoothstep(112.0, 150.0, camY));
#else
    return max(max(far * 0.95, 150.0), seaHold);
#endif
}
float seaCoarse(vec3 p, float mask) {
    float n = cloudNoise(vec3(p.xz / 1500.0, 0.13)).r, m = cloudNoise(vec3(p.xz / 420.0, 0.57)).g;
    // Rolling swells carry round heads of very different height, with deep blue gaps between them.
    float k = cloudNoise(vec3(p.xz / 640.0 + 0.3, 0.83)).b;
    float hill = smoothstep(0.42, 0.80, n) * 0.55 + smoothstep(0.25, 0.75, m) * 0.40 + smoothstep(0.35, 0.75, k) * 0.30;
    float top = SEA_LOW + 6.0 + (SEA_TOP - SEA_LOW) * hill * mask;
    return (top - p.y) / 46.0 - (1.0 - mask) * 0.6;
}
float seaDetail(vec3 p, float d, float t) {
    vec4 n = cloudNoise(p / 165.0);
    float lump = (1.0 - n.g) * 0.52 + (1.0 - n.b) * 0.26;
    if (t < 1500.0) lump += (1.0 - cloudNoise(p / 52.0 + 0.6).b) * 0.17; else lump += 0.10;
    return d + 0.26 - lump;
}

struct CloudLight { vec3 key; vec3 lit; vec3 mid; vec3 shade; vec3 away; vec4 w; float time; vec3 wind; };

CloudLight cloudLight(vec3 sunDir, float time) {
    CloudLight L;
    L.key = keyDirection(sunDir);
    // A light at the horizon would only graze the clouds: raise it a little so their sides model nicely.
    L.key = normalize(vec3(L.key.x, max(L.key.y, 0.16), L.key.z));
    L.lit = mood(M_CLOUD_LIT); L.mid = mood(M_CLOUD_MID); L.shade = mood(M_CLOUD_SHADE); L.away = mood(M_CLOUD_AWAY);
    L.w = moodWeights(); L.time = time;
    L.wind = vec3(time * 5.0, 0.0, time * 2.2) * CLOUD_SPEED;
    return L;
}

vec3 paintCloud(CloudLight L, vec3 p, vec3 dir, float od, float h, float t, bool sea) {
    float mu = dot(dir, L.key);
    float direct = exp(-od * 1.05), soft = exp(-od * 0.26);
    float s = direct * 0.66 + soft * 0.34;                 // 0 deep inside .. 1 facing the light
    if (sea) s *= mix(0.10, 1.0, max(smoothstep(0.16, 0.68, h), 0.65 * (1.0 - seaMask(t * length(dir.xz), 0.0))));   // the gaps between the heads sink into blue
    float toward = smoothstep(-0.55, 0.85, mu);
    vec3 lit = mix(L.away, L.lit, toward);
    // Night: only the clouds around the moon shine, the others stay dark blue.
    float near = pow(saturate(mu * 0.5 + 0.5), 9.0);
    lit *= mix(1.0, (sea ? 0.05 : 0.12) + (sea ? 0.55 : 1.35) * near, L.w.x);
    vec3 mid = L.mid * mix(1.0, 0.35 + 1.1 * near, L.w.x);
    // Drifting tints: mother of pearl by day, rose and gold at sunset, nebula colours at night.
    if (CLOUD_COLORS > 0.0) {
        float n = cloudNoise(p / 2600.0 + 0.21).r * 2.2 + mu * 0.9 + h * 0.5;
        vec3 pearl = 0.5 + 0.5 * cos(TAU * (n * 1.15 + vec3(0.02, 0.36, 0.64)));
        vec3 night = mix(vec3(0.70, 0.95, 1.25), mix(vec3(1.35, 0.62, 1.10), vec3(0.45, 1.30, 1.15), smoothstep(0.35, 0.65, pearl.g)), 0.75 * smoothstep(0.35, 0.8, pearl.r));
        vec3 tint = mix(mix(vec3(1.0), 0.72 + 0.56 * pearl, 0.35), night, L.w.x);
        tint = mix(vec3(1.0), tint, min(CLOUD_COLORS, 1.5) * (1.0 - 0.85 * cloudSummer));      // summer clouds are pure white
        lit *= tint; mid *= mix(vec3(1.0), tint, 0.8);
    }
    vec3 shade = L.shade * mix(0.70, 1.25, h);
    vec3 c = mix(shade, mid, smoothstep(0.03, 0.42, s));
    c = mix(c, lit, smoothstep(0.34, 0.92, s));
    // Warm light bouncing into the undersides at sunset.
    if (!sea) c += L.mid * vec3(1.0, 0.55, 0.7) * smoothstep(0.22, 0.0, h) * 0.10 * L.w.y * (1.0 - L.w.x);
    // Silver lining: thin edges in front of the sun or moon burn bright.
    c += L.lit * (hg(mu, 0.80) * 0.55 + hg(mu, 0.45) * 0.25) * direct * mix(0.7, 0.55, L.w.x);
    return c;
}

// Marches one layer between t0 and t1. acc = colour, transmittance; depth = distance of the visible cloud (weighted).
void marchLayer(bool sea, vec3 ro, vec3 dir, float t0, float t1, float dither, int steps, bool cheap, CloudLight L, vec3 haze,
                inout vec4 acc, inout vec2 depth) {
    if (t1 <= t0) return;
    float fine = sea ? 7.0 : 18.0, grow = sea ? 0.017 : 0.007;
    float skip = sea ? 2.4 : 3.8;
    float t = t0 + dither * (fine + t0 * grow) * skip;
    int empty = 3;
    float stride = 0.0;
    vec2 column = vec2(0.0);
    int maxSteps = min(steps, 48);
    for (int i = 0; i < maxSteps; i++) {
        if (t > t1 || acc.a < 0.015) break;
        float ds = fine + t * grow;
        vec3 p = ro + dir * t + L.wind * (sea ? 0.4 : 1.0);
        float h = 0.0, d, mask = 1.0;
        if (sea) { mask = seaMask(t * length(dir.xz), ro.y); h = saturate((p.y - SEA_LOW) / (SEA_TOP - SEA_LOW)); d = mask > 0.0 ? seaCoarse(p, mask) : -1.0; }
        else d = cumulusCoarse(p, true, column, h);
        if (d < -0.26) { empty++; stride = empty > 2 ? ds * skip : ds; t += stride; continue; }
        d = sea ? seaDetail(p, d, t) : cumulusDetail(p, d, h, t);
        if (d <= 0.0) { empty++; stride = empty > 4 ? ds * 1.8 : ds; t += stride; continue; }
        if (empty > 2 && !cheap) { empty = 0; t += ds * dither - stride; continue; }   // go back to the last clear point and look closer
        empty = 0;
        float sigma = saturate(d * (sea ? 6.0 : 7.0)) * (sea ? 0.085 : 0.050);
        // Towards the light.
        float od = 0.0, l = sea ? 5.0 : 15.0, lt = 0.0;
        int ln = cheap ? 2 : 3;
        vec2 near = column;
        for (int k = 0; k < ln; k++) {
            lt += l;
            vec3 q = p + L.key * lt;
            float qh, qd;
            if (sea) { qd = seaCoarse(q, mask); if (qd > -0.26) qd = seaDetail(q, qd, k < 2 ? t : 1e5); }
            else { qd = cumulusCoarse(q, k > 2, near, qh); if (qd > -0.26) qd = cumulusDetail(q, qd, qh, k < 2 ? t : 1e5); }
            od += saturate(qd * 6.0) * l * (sea ? 0.085 : 0.032);
            l *= 1.9;
            if (od > 14.0) break;                             // no light left
        }
        vec3 c = paintCloud(L, p, dir, od, h, t, sea);
        // Distance: far clouds melt into the colours of the horizon.
        float air = 1.0 - exp(-max(t - 600.0, 0.0) / (sea ? 5200.0 : 8200.0));
        c = mix(c, haze, air * mix(0.72, 0.85, L.w.x));
        float a = 1.0 - exp(-sigma * ds);
        a *= smoothstep(CLOUD_FAR, CLOUD_FAR * 0.70, t);
        acc.rgb += acc.a * a * c;
        depth += acc.a * a * vec2(t, 1.0);
        acc.a *= 1.0 - a;
        t += ds;
    }
}

// Colour (premultiplied) and transmittance of all clouds along a ray, up to tMax. outDist = how far away they are.
vec4 renderClouds(vec3 ro, vec3 dir, float tMax, vec3 sunDir, float time, float dither, int steps, bool cheap, out float outDist) {
    outDist = CLOUD_FAR;
    vec4 acc = vec4(0.0, 0.0, 0.0, 1.0);
#if CLOUDS == 1
    cloudWeather();
    CloudLight L = cloudLight(sunDir, time);
    tMax = min(tMax, CLOUD_FAR);
    float dy = abs(dir.y) < 1e-4 ? 1e-4 : dir.y;
    vec2 cu = vec2(CU_BASE - ro.y, cuTop() - ro.y) / dy, se = vec2(SEA_LOW - ro.y, SEA_TOP - ro.y) / dy;
    if (cu.x > cu.y) cu = cu.yx;
    if (se.x > se.y) se = se.yx;
    cu = vec2(max(cu.x, 0.0), min(cu.y, tMax)); se = vec2(max(se.x, 0.0), min(se.y, min(tMax, 8000.0)));
    vec3 haze = skyGradient(normalize(vec3(dir.x, max(dir.y, 0.03), dir.z)), sunDir);
    vec2 depth = vec2(0.0);
#if CLOUD_SEA > 0
    float seaStart = seaMask(1e4, ro.y) > 0.0 ? 60.0 : 0.0;
    se.x = max(se.x, min(seaStart, 30.0));
    se.x = max(se.x, seaBegin(ro.y) / max(length(dir.xz), 0.05));       // nothing of it is nearer
    bool seaFirst = se.x <= cu.x;
    int seaSteps = steps >> 1;
    if (seaFirst) marchLayer(true, ro, dir, se.x, se.y, dither, seaSteps, cheap, L, haze, acc, depth);
#endif
    marchLayer(false, ro, dir, cu.x, cu.y, dither, steps, cheap, L, haze, acc, depth);
#if CLOUD_SEA > 0
    if (!seaFirst) marchLayer(true, ro, dir, se.x, se.y, dither, seaSteps, cheap, L, haze, acc, depth);
#endif
    if (depth.y > 0.001) outDist = depth.x / depth.y;
#endif
    return acc;
}

// Soft shadow of the cumulus on the ground.
float cloudShadow(vec3 worldPos, vec3 lightDir, float time) {
#if CLOUDS == 1
    cloudWeather();
    vec3 p = worldPos + lightDir * ((CU_BASE + 90.0 - worldPos.y) / max(lightDir.y, 0.2)) + vec3(time * 5.0, 0.0, time * 2.2) * CLOUD_SPEED;
    return 1.0 - mix(0.55, 0.38, cloudSummer) * smoothstep(0.25, 0.9, cumulusCover(p.xz));
#else
    return 1.0;
#endif
}
#endif
