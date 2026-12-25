// SnyderX - coordinate spaces.
#ifndef SPACE_GLSL
#define SPACE_GLSL

uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferPreviousProjection;
uniform mat4 gbufferPreviousModelView;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform float viewWidth;
uniform float viewHeight;

vec2 screenSize() { return vec2(viewWidth, viewHeight); }
vec3 screenToView(vec2 uv, float depth) {
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return p.xyz / p.w;
}
vec3 viewToScreen(vec3 v) {
    vec4 p = gbufferProjection * vec4(v, 1.0);
    return p.xyz / p.w * 0.5 + 0.5;
}
vec3 viewToPlayer(vec3 v) { return mat3(gbufferModelViewInverse) * v + gbufferModelViewInverse[3].xyz; }
vec3 playerToView(vec3 p) { return mat3(gbufferModelView) * p + gbufferModelView[3].xyz; }
// Distance along the view axis for a depth buffer value.
float linearDepth(float d) { return gbufferProjection[3][2] / ((d * 2.0 - 1.0) + gbufferProjection[2][2]); }

// Land that the Voxy mod draws beyond the reach of the normal depth buffer: its distance along the view axis, 0 = none there.
#ifdef VOXY
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProj;
uniform int vxRenderDistance;       // in chunks
float farLandRaw(vec2 uv) {
    float d = textureLod(vxDepthTexTrans, uv, 0.0).r;
    return d <= 0.0 || d >= 1.0 ? 0.0 : vxProj[3][2] / ((d * 2.0 - 1.0) + vxProj[2][2]);
}
float farLand(vec2 uv) {
    float l = farLandRaw(uv);
    if (l > 0.0) return l;
    // Hairline cracks where Voxy's levels of detail meet: nothing here, but land right above and below. Close them.
    vec2 o = vec2(0.0, 2.0 / viewHeight);
    float low = farLandRaw(uv - o);
    if (low <= 0.0) return 0.0;
    float top = farLandRaw(uv + o);
    if (top <= 0.0) return 0.0;
    vec3 v = screenToView(uv, 0.5);
    return (mat3(gbufferModelViewInverse) * v).y < -0.004 * length(v) ? 2.0 / (1.0 / low + 1.0 / top) : 0.0;
}
#else
float farLand(vec2 uv) { return 0.0; }
#endif
// The same three questions for every pixel, near or far. depth: its value in the normal depth buffer.
bool isSky(vec2 uv, float depth) { return depth >= 1.0 && farLand(uv) <= 0.0; }
float sceneLinear(vec2 uv, float depth) {
    float l = depth >= 1.0 ? farLand(uv) : 0.0;
    return l > 0.0 ? l : linearDepth(depth);
}
vec3 sceneToView(vec2 uv, float depth) {
    float l = depth >= 1.0 ? farLand(uv) : 0.0;
    if (l <= 0.0) return screenToView(uv, depth);
    vec3 v = screenToView(uv, 0.5);
    return v * (l / -v.z);
}

// Where a player space point was on screen last frame.
vec2 reproject(vec3 playerPos) {
    vec3 prev = playerPos + cameraPosition - previousCameraPosition;
    vec4 c = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(prev, 1.0));
    return c.xy / c.w * 0.5 + 0.5;
}

#endif
