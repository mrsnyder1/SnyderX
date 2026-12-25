#version 430 compatibility
// SnyderX - lines arrive as strips without any width: each pair of vertices is moved apart here, as the game does.
#include "/lib/common.glsl"
uniform int frameCounter;
uniform float viewWidth, viewHeight;
out vec4 glcolor;
out vec2 lmcoord;
void main() {
    glcolor = gl_Color;
    lmcoord = vec2(0.0, 1.0);
    const float lift = 1.0 - 1.0 / 256.0;                       // a little towards the eye, off the face of the block
    vec4 a = gl_ProjectionMatrix * vec4((gl_ModelViewMatrix * gl_Vertex).xyz * lift, 1.0);
    vec4 b = gl_ProjectionMatrix * vec4((gl_ModelViewMatrix * vec4(gl_Vertex.xyz + gl_Normal, 1.0)).xyz * lift, 1.0);
    vec2 size = vec2(viewWidth, viewHeight);
    vec2 along = (b.xy / b.w - a.xy / a.w) * size;
    along = dot(along, along) > 1e-8 ? normalize(along) : vec2(1.0, 0.0);
    vec2 aside = vec2(-along.y, along.x) * max(viewHeight / 1080.0 * 1.7, 1.5) / size;
    if (aside.x < 0.0) aside = -aside;
    a.xy += (gl_VertexID % 2 == 0 ? aside : -aside) * a.w;
    gl_Position = a;
#ifdef TAA
    gl_Position.xy += taaOffset(frameCounter) * 2.0 / size * gl_Position.w;
#endif
}
