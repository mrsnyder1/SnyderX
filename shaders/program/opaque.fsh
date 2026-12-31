// SnyderX - fragment stage of everything opaque: writes the surface description that deferred1 lights.
#include "/lib/common.glsl"
#include "/lib/materials.glsl"
#include "/lib/foliage.glsl"

in vec2 texcoord;
in vec2 lmcoord;
in vec4 glcolor;
in vec3 normal;
in vec4 tangent;
in vec3 playerPos;
flat in int matId;
flat in vec2 texMid;
in vec2 texHalf;
in float plantHeight;

uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;
uniform vec4 entityColor;
uniform vec3 cameraPosition;
uniform int frameCounter;

/* RENDERTARGETS: 1,2,3 */
layout(location = 0) out vec4 outAlbedo;
layout(location = 1) out vec4 outNormal;
layout(location = 2) out vec4 outMaterial;

#if defined PROG_TERRAIN
// Brightness of the texture at a place on this face, never reaching into its neighbours on the atlas. Holes count as deep.
float texHeight(vec2 uv, float lod, float hole) {
    vec2 h = max(texHalf - 0.5 / vec2(textureSize(gtexture, 0)), vec2(0.0));
    vec4 t = textureLod(gtexture, clamp(uv, texMid - h, texMid + h), lod);
    return t.a < 0.1 ? hole : luminance(t.rgb);
}
#endif

void main() {
    vec4 tex = texture(gtexture, texcoord);
    vec4 albedo;
    float ao = 1.0;
#if defined PROG_TERRAIN
    // separateAo: the vertex colour's alpha holds the vanilla ambient occlusion.
    albedo = vec4(tex.rgb * glcolor.rgb, tex.a);
    ao = glcolor.a;
#else
    albedo = tex * glcolor;
#endif
    if (albedo.a < 0.1) discard;
#if defined PROG_DITHERED
    // Player skins, slimes and the like are drawn as "translucent" by the game. They are lit like everything else; what is
    // really see-through becomes a fine pattern of holes, which temporal anti-aliasing blends into transparency.
    if (albedo.a < 0.95 && albedo.a < ign(gl_FragCoord.xy, frameCounter)) discard;
#endif
#if defined PROG_TERRAIN
    // Texture depth: lights and darks of a texture move apart around its own average, and its bright parts stand out as relief.
    bool leafy = isLeaves(matId), plant = isPlant(matId);
    vec2 px = fwidth(texcoord) * vec2(textureSize(gtexture, 0));
    float texLod = max(log2(max(max(px.x, px.y), 1e-4)), 0.0);
    float nearBy = 1.0 - smoothstep(1.0, 3.0, texLod);
    vec2 slope = vec2(0.0);
    if (TEXTURE_DEPTH + FOLIAGE_SHADE > 0.0 && !isEmitter(matId) && matId != ID_LAVA && texLod < 3.0) {
        float sum = 0.0, n = 0.0;
        for (int i = 0; i < 4; i++) {
            vec4 t = textureLod(gtexture, texMid + texHalf * (vec2(i & 1, i >> 1) - 0.5), 3.0);      // a quarter of the texture each
            sum += luminance(t.rgb) * t.a; n += t.a;
        }
        float mean = n > 0.5 ? sum / n : luminance(tex.rgb);
        float ratio = clamp((luminance(tex.rgb) + 0.03) / (mean + 0.03), 0.4, 1.9);
        float k = leafy || plant ? 0.75 * FOLIAGE_SHADE : (normal.y > 0.9 && albedo.g > max(albedo.r, albedo.b) * 1.12 ? 0.22 : 0.42) * TEXTURE_DEPTH;
        albedo.rgb = saturate(albedo.rgb * pow(ratio, k));
        // The hollows between leaves lie in shade.
        if (leafy) ao *= mix(1.0, mix(0.42, 1.0, smoothstep(0.60, 1.12, ratio)), saturate(FOLIAGE_SHADE));
        if (!plant && nearBy > 0.0) {
            vec2 e = 1.0 / vec2(textureSize(gtexture, 0));
            float hole = leafy ? mean * 0.45 : mean;
            slope = vec2(texHeight(texcoord + vec2(e.x, 0.0), 0.0, hole) - texHeight(texcoord - vec2(e.x, 0.0), 0.0, hole),
                         texHeight(texcoord + vec2(0.0, e.y), 0.0, hole) - texHeight(texcoord - vec2(0.0, e.y), 0.0, hole)) / (mean + 0.15);
            slope = clamp(slope, -0.8, 0.8) * nearBy * (leafy ? 0.60 * FOLIAGE_SHADE : 0.38 * TEXTURE_DEPTH);
        }
    }
    if (plant && matId != ID_CORAL) ao *= mix(1.0, mix(0.26, 1.0, smoothstep(0.0, 0.85, plantHeight)), min(FOLIAGE_SHADE, 1.3) * 0.95);
    albedo.rgb = blossom(matId, albedo.rgb, playerPos + cameraPosition);
    {
        float j = jungleTint(glcolor.rgb);
        if (j > 0.0) albedo.rgb = mix(albedo.rgb, jungleGround(albedo.rgb, playerPos + cameraPosition), j);
        float g = woodTint(glcolor.rgb);
        if (g > 0.0) {
            albedo.rgb = mix(albedo.rgb, woodGround(albedo.rgb, playerPos + cameraPosition), g);
            // Some blades of grass carry blue blossoms.
            vec2 tp = floor(texcoord * vec2(textureSize(gtexture, 0)));
            if (plant && plantHeight > 0.45 && hash12(floor(playerPos.xz + cameraPosition.xz) * 0.37 + floor(tp * 0.5)) < 0.13) albedo.rgb = mix(albedo.rgb, vec3(0.36, 0.42, 1.0), g);
        }
    }
#endif
#if defined PROG_ENTITY
    albedo.rgb = mix(albedo.rgb, entityColor.rgb, entityColor.a);
#endif
    int id = matId;
    vec3 N = normalize(gl_FrontFacing ? normal : -normal);

#if defined PROG_TERRAIN
    if (dot(slope, slope) > 1e-6 && length(tangent.xyz) > 0.1) {
        vec3 T = normalize(tangent.xyz - N * dot(N, tangent.xyz));
        vec3 B = cross(N, T) * tangent.w;
        N = normalize(N - T * slope.x - B * slope.y);
    }
#endif

    float smoothness, f0, metal;
    builtinMaterial(id, albedo.rgb, smoothness, f0, metal);
    float emission = 0.0;
    if (isEmitter(id)) emission = emissiveMask(id, albedo.rgb);
    else if (isOre(id)) emission = oreMask(id, tex.rgb);
#if defined PROG_EMISSIVE
    emission = 1.0;
#endif

#if PBR_PACK == 1
    // LabPBR resource packs: specular map (smoothness, F0/metal, -, emission) and normal map.
    vec4 spec = texture(specular, texcoord);
    if (spec.r + spec.g > 0.004) {
        smoothness = spec.r;
        f0 = spec.g;
        metal = spec.g >= 229.5 / 255.0 ? 1.0 : 0.0;
        if (spec.a < 0.999) emission = max(emission, spec.a * 255.0 / 254.0);
    }
    vec4 nm = texture(normals, texcoord);
    if (nm.a > 0.0 && abs(nm.x - 0.5) + abs(nm.y - 0.5) > 0.003 && length(tangent.xyz) > 0.1) {
        vec3 tn = vec3(nm.xy * 2.0 - 1.0, 0.0);
        tn.z = sqrt(max(1.0 - dot(tn.xy, tn.xy), 0.0));
        vec3 T = normalize(tangent.xyz - N * dot(N, tangent.xyz));
        vec3 B = cross(N, T) * tangent.w;
        N = normalize(mat3(T, B, N) * tn);
        ao *= nm.b > 0.0 ? nm.b : 1.0;
    }
#endif

    // Surfaces are never perfectly uniform: let polish vary a little across a block.
    if (smoothness > 0.3 && metal < 0.5 && !isGlass(id)) {
        float l = luminance(albedo.rgb);
        smoothness *= 0.9 + 0.1 * saturate(l * 2.0);
    }

    outAlbedo = vec4(albedo.rgb, ao);
    outNormal = vec4(encodeNormal(N), lmcoord.x, lmcoord.y);
    outMaterial = vec4(smoothness, metal > 0.5 ? 1.0 : min(f0, 0.89), emission, float(id) / 255.0);
}
