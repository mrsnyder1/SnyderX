// SnyderX - where every animal of the ocean in the sky is right now. Written once a frame by prepare.csh.
// Row 0: position from the camera, length. Row 1: forward, phase of the swimming stroke. Row 2: up, kind.
// Row 3: middle and radius of a school. Row 4: its heading, 1 = circling. Rows 5 and on: its fish.
#define WEB_WRITE
#include "/lib/skylight.glsl"
layout(rgba32f) uniform image2D life_img;
// How far every body has moved off its own way to keep clear of the others (row 0) and how fast (row 1), what it wants to do next (row 4), and where that turns its head (row 3). Kept between frames.
layout(rgba32f) uniform image2D steer_img;

const int BODIES = ANIMALS + JELLIES + SCHOOLS;
vec4 bodyP[BODIES];         // position from the camera, size
vec3 bodyF[BODIES], bodyU[BODIES], bodyV[BODIES], bodyO[BODIES], bodyS[BODIES], bodyT[BODIES], bodyPush[BODIES];    // forward, up, speed, way off the path, speed of that
vec4 bodyA[BODIES], bodyB[BODIES];                                                                    // two capsules: half axis, radius
vec3 bodyC[BODIES], bodyE[BODIES];                                                                    // and their middles
float bodyLow[BODIES], bodyR[BODIES];                                                                 // lowest height, radius around everything

vec3 wrapLife(vec3 p, vec3 cam) { p.xz = mod(p.xz - cam.xz + LIFE_AREA * 0.5, LIFE_AREA) - LIFE_AREA * 0.5; return p; }
float lifeHash(float n, float k) { return hash12(vec2(n * 7.31 + 3.0, k * 13.7 + 1.0)); }

// group: animals of one group share their way. off: place inside the group.
void swim(int i, float group, vec3 off, int kind, float len, float speed, float sway, float low, float high, float stroke, vec3 cam, float t) {
    float head = lifeHash(group, 1.0) * TAU, w = 0.035 + 0.045 * lifeHash(group, 2.0), wy = 0.05 + 0.05 * lifeHash(group, 3.0);
    vec3 d = vec3(cos(head), 0.0, sin(head)), side = vec3(-d.z, 0.0, d.x);
    float a = t * w + lifeHash(group, 4.0) * TAU - off.x * 0.0012, b = t * wy + lifeHash(group, 5.0) * TAU - off.x * 0.004;
    float dive = kind == 0 ? 55.0 : 70.0;
    vec3 p = vec3(lifeHash(group, 6.0), 0.0, lifeHash(group, 7.0)) * LIFE_AREA + d * (speed * t + off.x) + side * (sway * sin(a) + off.z);
    p.y = mix(low, high, lifeHash(group, 8.0)) + dive * sin(b) + off.y;
    vec3 v = d * speed + side * sway * w * cos(a) + vec3(0.0, dive * wy * cos(b), 0.0);
    int me = i;
    bodyO[me] = imageLoad(steer_img, ivec2(me, 0)).xyz; bodyS[me] = imageLoad(steer_img, ivec2(me, 1)).xyz;
    bodyT[me] = imageLoad(steer_img, ivec2(me, 3)).xyz; bodyPush[me] = imageLoad(steer_img, ivec2(me, 4)).xyz;
    vec3 ahead = normalize(v), turn = bodyT[me];
    vec3 f = normalize(v + turn - ahead * min(dot(turn, ahead), 0.0));           // they look where they are going, and never swim backwards
    if (kind == 6) f = d;                                                       // jellyfish stay upright and drift
    float roll = 0.35 * sin(a) + 0.18 * sin(t * 0.21 + float(i) * 2.3);
    vec3 up = normalize(vec3(0.0, 1.0, 0.0) + side * roll);
    up = normalize(up - f * dot(up, f));
    float size = len * 1.18;
    bodyP[me] = vec4(p, size); bodyF[me] = f; bodyU[me] = up; bodyV[me] = v;
    bodyLow[me] = len * (kind == 6 ? 0.62 : 0.38); bodyR[me] = size * 0.60;
    // The body in two capsules: trunk and fins, or wings and tail.
    vec3 wide = cross(f, up);
    bodyC[me] = vec3(0.0); bodyE[me] = f * 0.18 * size;
    if (kind == 4)      { bodyA[me] = vec4(wide * 0.46, 0.21); bodyB[me] = vec4(f * 0.42, 0.07); bodyE[me] = vec3(0.0); bodyC[me] = f * 0.03 * size; }
    else if (kind == 5) { bodyA[me] = vec4(f * 0.20, 0.20); bodyB[me] = vec4(wide * 0.38, 0.08); }
    else if (kind == 6) { bodyA[me] = vec4(up * 0.30, 0.285); bodyB[me] = bodyA[me]; bodyC[me] = up * -0.12 * size; bodyE[me] = bodyC[me]; }
    else {
        bodyA[me] = vec4(f * 0.41, kind == 0 ? 0.145 : kind == 2 ? 0.13 : 0.16);
        bodyB[me] = vec4(wide * (kind == 0 ? 0.32 : kind == 3 ? 0.20 : 0.15), 0.05);
    }
    bodyA[me] *= size; bodyB[me] *= size;
    imageStore(life_img, ivec2(i, 1), vec4(f, mod(t * stroke + float(i) * 1.7, TAU)));
    imageStore(life_img, ivec2(i, 2), vec4(up, float(kind)));
}

// Shortest way between two capsules, from the second to the first. w: that direction and the free space between them.
void between(vec3 p, vec4 a, vec4 b, inout vec4 w) {
    float aa = dot(a.xyz, a.xyz) + 1e-3, bb = dot(b.xyz, b.xyz) + 1e-3, ab = dot(a.xyz, b.xyz), pa = dot(p, a.xyz), pb = dot(p, b.xyz);
    float s = clamp((ab * pb - pa * bb) / max(aa * bb - ab * ab, 1e-2), -1.0, 1.0);
    float t = clamp((ab * s + pb) / bb, -1.0, 1.0);
    s = clamp((ab * t - pa) / aa, -1.0, 1.0);
    vec3 d = p + a.xyz * s - b.xyz * t;
    float l = length(d), gap = l - a.w - b.w;
    if (gap < w.w) w = vec4(l > 0.5 ? d / l : vec3(0.0, 1.0, 0.0), gap);
}
vec4 nearest(int i, int j, vec3 d) {
    vec4 w = vec4(0.0, 1.0, 0.0, 1e9);
    between(d + bodyC[i] - bodyC[j], bodyA[i], bodyA[j], w);
    between(d + bodyC[i] - bodyE[j], bodyA[i], bodyB[j], w);
    between(d + bodyE[i] - bodyC[j], bodyB[i], bodyA[j], w);
    between(d + bodyE[i] - bodyE[j], bodyB[i], bodyB[j], w);
    return w;
}

// Every body looks a few seconds ahead and turns away from what it would run into; afterwards it drifts back to its own way.
const float LOOK_AHEAD = 10.0;
void steer(float dt, bool moving, int groups, int turn_) {
    // Only every groups-th body looks around in one frame; the others keep to what they decided last.
    for (int i = turn_; i < BODIES; i += groups) {
        vec3 sum = vec3(0.0), pi = bodyP[i].xyz + bodyO[i], vi = bodyV[i] + bodyS[i];
        float mi = sq(bodyP[i].w), ri = bodyR[i] + 60.0;
        for (int j = 0; j < BODIES; j++) {
            if (j == i) continue;
            vec3 d = pi - bodyP[j].xyz - bodyO[j];
            d.xz -= LIFE_AREA * round(d.xz / LIFE_AREA);
            vec3 v = moving ? vi - bodyV[j] - bodyS[j] : vec3(0.0);
            float when = clamp(-dot(d, v) / (dot(v, v) + 1.0), 0.0, LOOK_AHEAD);
            vec3 then = d + v * when;
            float reach = ri + bodyR[j];
            if (dot(then, then) > reach * reach) continue;
            float mj = sq(bodyP[j].w), share = mj / (mi + mj);                              // the small ones give way
            if (dot(d, d) < reach * reach) {
                vec4 now = nearest(i, j, d);
                sum += now.xyz * 75.0 * sq(max(1.0 - now.w / 60.0, 0.0)) * share;
            }
            if (when > 0.0) {
                vec4 soon = nearest(i, j, then);
                vec3 push = soon.xyz * 44.0 * clamp(1.0 - soon.w / 50.0, 0.0, 1.5) * (1.0 - 0.8 * when / LOOK_AHEAD);
                sum += (push - bodyF[i] * dot(push, bodyF[i]) * 0.7) * share;               // turn aside rather than brake
            }
        }
        bodyPush[i] = sum;
    }
    for (int i = 0; i < BODIES; i++) {
        vec3 want = bodyPush[i] - bodyO[i] * 0.05;
        want *= min(1.0, 55.0 / max(length(want), 1e-3));
        bodyS[i] = moving ? mix(want, bodyS[i], exp(-dt * 3.0)) : want;
        bodyO[i] += bodyS[i] * dt;
        // The head follows slowly, large animals slowest, and never turns far from the way they swim.
        vec3 look = bodyS[i] * vec3(1.0, 0.6, 1.0);
        look *= min(1.0, 0.85 * length(bodyV[i]) / max(length(look), 1e-3));
        bodyT[i] = mix(look, bodyT[i], exp(-dt / mix(0.7, 2.2, smoothstep(60.0, 320.0, bodyP[i].w))));
        bodyO[i].y = clamp(bodyO[i].y, bodyLow[i] - bodyP[i].y, max(560.0 - bodyP[i].y, 0.0));
    }
}

// One fish of a school, from the middle of the school.
void placeFish(int s, int i, float t) {
    float g = 60.0 + float(s), head = lifeHash(g, 1.0) * TAU, size = mix(85.0, 150.0, lifeHash(g, 2.0));
    vec3 d = vec3(cos(head), 0.0, sin(head));
    float n = float(s * SCHOOL_FISH + i);
    vec3 h = vec3(lifeHash(n, 21.0), lifeHash(n, 22.0), lifeHash(n, 23.0)), q;
    if (s % 2 == 0) {
        float r = size * (0.30 + 0.70 * sqrt(h.y)), a = h.x * TAU + t * 20.0 / r;
        q = vec3(cos(a) * r, (h.z - 0.5) * size * 0.75 + 8.0 * sin(a * 3.0 + n), sin(a) * r);
    } else {
        float along = (h.x - 0.5) * 2.0 * size;
        q = d * along + vec3(-d.z, 0.0, d.x) * ((h.y - 0.5) * size * 0.7 + 14.0 * sin(t * 0.5 + along * 0.03)) + vec3(0.0, (h.z - 0.5) * size * 0.45 + 9.0 * sin(t * 0.4 + along * 0.022), 0.0);
    }
    imageStore(life_img, ivec2(i, 5 + s), vec4(q, 9.0 + 7.0 * fract(h.x * 17.0)));
}

void writeLife(vec3 cam, float t) {
    // Humpback whales, one with a calf at her side.
    swim(0, 1.0, vec3(0.0), 0, 270.0, 17.0, 160.0, 130.0, 210.0, 0.85, cam, t);
    swim(1, 2.0, vec3(0.0), 0, 235.0, 15.0, 140.0, 180.0, 300.0, 0.95, cam, t);
    swim(2, 1.0, vec3(-60.0, -45.0, 95.0), 0, 110.0, 17.0, 160.0, 130.0, 210.0, 1.50, cam, t);
    swim(3, 4.0, vec3(0.0), 0, 210.0, 16.0, 150.0, 120.0, 260.0, 1.00, cam, t);
    swim(48, 5.0, vec3(0.0), 0, 250.0, 16.0, 170.0, 200.0, 320.0, 0.90, cam, t);
    swim(49, 6.0, vec3(0.0), 0, 190.0, 18.0, 140.0, 110.0, 200.0, 1.10, cam, t);
    // Giant manta rays.
    for (int i = 0; i < 4; i++) swim(50 + i, 70.0 + float(i), vec3(0.0), 4, 350.0 - 35.0 * float(i), 15.0, 190.0, 150.0, 300.0, 0.62, cam, t);
    // Jellyfish, from large to gigantic (after the solid animals).
    for (int i = 0; i < JELLIES; i++) swim(ANIMALS + i, 80.0 + float(i), vec3(0.0), 6, i % 3 == 0 ? 400.0 : i % 3 == 1 ? 280.0 : 190.0, 5.0, 90.0, 120.0, 300.0, 0.95 + 0.12 * float(i % 3), cam, t);
    // Orcas.
    for (int i = 0; i < 4; i++) swim(4 + i, 3.0, vec3(-float(i) * 90.0, float(i % 2) * 40.0, (float(i % 3) - 1.0) * 85.0), 1, 130.0 - 13.0 * float(i), 24.0, 180.0, 80.0, 200.0, 2.1, cam, t);
    // Sharks go alone.
    for (int i = 0; i < 8; i++) swim(8 + i, 10.0 + float(i), vec3(0.0), 3, 85.0 + 14.0 * float(i % 4), 19.0, 210.0, 40.0, 260.0, 2.2, cam, t);
    // Manta rays, turtles.
    for (int i = 0; i < 4; i++) swim(16 + i, 20.0 + float(i / 2), vec3(-float(i % 2) * 120.0, float(i % 2) * 26.0, float(i % 2) * 70.0), 4, 115.0 - 12.0 * float(i), 14.0, 170.0, 50.0, 170.0, 1.25, cam, t);
    for (int i = 0; i < 4; i++) swim(20 + i, 25.0 + float(i), vec3(0.0), 5, 60.0 + 6.0 * float(i), 9.0, 120.0, 30.0, 140.0, 1.35, cam, t);
    // Dolphins in six pods.
    for (int i = 0; i < 24; i++) {
        float k = float(i % 4), g = 30.0 + float(i / 4);
        swim(24 + i, g, vec3(-k * 62.0 + 30.0 * lifeHash(float(i), 11.0), 60.0 * (lifeHash(float(i), 12.0) - 0.5), (k - 1.5) * 52.0), 2, 62.0 + 16.0 * lifeHash(float(i), 13.0), 30.0, 150.0, 45.0, 240.0, 4.2, cam, t);
    }
    for (int s = 0; s < SCHOOLS; s++) {
        float g = 60.0 + float(s), head = lifeHash(g, 1.0) * TAU, size = mix(85.0, 150.0, lifeHash(g, 2.0));
        bool ring = s % 2 == 0;
        vec3 d = vec3(cos(head), 0.0, sin(head));
        vec3 p = vec3(lifeHash(g, 3.0), 0.0, lifeHash(g, 4.0)) * LIFE_AREA + d * t * (ring ? 4.0 : 16.0);
        p.y = mix(35.0, 240.0, lifeHash(g, 5.0)) + 25.0 * sin(t * 0.09 + g);
        int me = ANIMALS + JELLIES + s;
        bodyP[me] = vec4(p, size * 1.25); bodyF[me] = d; bodyU[me] = vec3(0.0, 1.0, 0.0); bodyV[me] = d * (ring ? 4.0 : 16.0);
        bodyO[me] = imageLoad(steer_img, ivec2(me, 0)).xyz; bodyS[me] = imageLoad(steer_img, ivec2(me, 1)).xyz; bodyT[me] = vec3(0.0); bodyPush[me] = imageLoad(steer_img, ivec2(me, 4)).xyz;
        bodyC[me] = bodyE[me] = vec3(0.0); bodyLow[me] = 30.0; bodyR[me] = size * 1.1;
        bodyA[me] = ring ? vec4(d * 0.60, 0.42) * size : vec4(d * 0.80, 0.40) * size;
        bodyB[me] = ring ? vec4(vec3(-d.z, 0.0, d.x) * 0.60, 0.42) * size : bodyA[me];
        imageStore(life_img, ivec2(s, 4), vec4(d, ring ? 1.0 : 0.0));
#ifndef FISH_APART
        for (int i = 0; i < SCHOOL_FISH; i++) placeFish(s, i, t);
#endif
    }

    // Keep clear of each other. After a jump in time everybody first finds a free place.
    vec3 clock = imageLoad(steer_img, ivec2(0, 2)).xyz;
    int turn_ = int(clock.z);
    float dt = t - clock.x;
    if (clock.y != 7.0 || dt < 0.0 || dt > 2.0) {
        for (int i = 0; i < BODIES; i++) { bodyO[i] = vec3(0.0); bodyS[i] = vec3(0.0); }
        for (int n = 0; n < 30; n++) steer(0.13, false, 1, 0);
        for (int i = 0; i < BODIES; i++) { bodyS[i] = vec3(0.0); bodyT[i] = vec3(0.0); }
    } else if (dt > 0.0) {
        int groups = clamp(int(0.05 / dt), 1, 12);
        turn_ = (turn_ + 1) % groups;
        steer(min(dt, 0.10), true, groups, turn_);
    }
    imageStore(steer_img, ivec2(0, 2), vec4(t, 7.0, float(turn_), 0.0));
    for (int i = 0; i < BODIES; i++) {
        imageStore(steer_img, ivec2(i, 0), vec4(bodyO[i], 0.0));
        imageStore(steer_img, ivec2(i, 1), vec4(bodyS[i], 0.0));
        imageStore(steer_img, ivec2(i, 3), vec4(bodyT[i], 0.0));
        imageStore(steer_img, ivec2(i, 4), vec4(bodyPush[i], 0.0));
        vec3 p = wrapLife(bodyP[i].xyz + bodyO[i], cam);
        p.y += oceanAbove(cam.y);
        if (i < ANIMALS + JELLIES) imageStore(life_img, ivec2(i, 0), vec4(p, bodyP[i].w));
        else imageStore(life_img, ivec2(i - ANIMALS - JELLIES, 3), vec4(p, bodyP[i].w));
    }
    //DEBUG
}
