// SnyderX - what each block is made of: light colours of the emitters, and the built-in surface materials.
#ifndef MATERIALS_GLSL
#define MATERIALS_GLSL

#include "/lib/common.glsl"

bool isOre(int id) { return id >= 100 && id <= 109; }        // stone with glowing specks: handled apart from the lamps
bool isEmitter(int id) { return (id >= ID_EMIT_FIRST && id <= ID_EMIT_LAST && !isOre(id)) || id == ID_PORTAL; }
bool isGlass(int id) { return id >= ID_GLASS && id <= ID_TINTED; }
bool isMetal(int id) { return id >= ID_IRON && id <= ID_METAL_PART; }


// Radiance that a light source block sends out (linear, before BLOCKLIGHT_STRENGTH). Brightness is in the length.
vec3 emitterColor(int id) {
    if (id == ID_PORTAL) return vec3(0.55, 0.18, 1.00) * 1.2;
    switch (id) {
        case 64: return vec3(1.00, 0.38, 0.08) * 3.0;  // lava
        case 65: return vec3(1.00, 0.38, 0.10) * 3.2;  // torch
        case 66: return vec3(1.00, 0.36, 0.10) * 2.6;  // lantern
        case 67: return vec3(1.00, 0.32, 0.06) * 2.8;  // fire
        case 68: return vec3(1.00, 0.34, 0.07) * 2.6;  // campfire
        case 69: return vec3(0.22, 0.78, 1.00) * 1.8;  // soul fire, torch, lantern
        case 70: return vec3(1.00, 0.10, 0.04) * 0.9;  // redstone torch, lit ore
        case 71: return vec3(1.00, 0.44, 0.14) * 2.6;  // redstone lamp
        case 72: return vec3(1.00, 0.56, 0.20) * 2.8;  // glowstone
        case 73: return vec3(0.72, 0.94, 1.00) * 2.8;  // sea lantern
        case 74: return vec3(1.00, 0.50, 0.20) * 2.6;  // shroomlight
        case 75: return vec3(1.00, 0.40, 0.08) * 2.4;  // jack o'lantern
        case 76: return vec3(0.95, 0.86, 1.00) * 2.0;  // end rod
        case 77: return vec3(0.70, 0.95, 1.00) * 3.0;  // beacon
        case 78: return vec3(1.00, 0.84, 0.42) * 2.8;  // ochre froglight
        case 79: return vec3(0.52, 1.00, 0.50) * 2.8;  // verdant froglight
        case 80: return vec3(1.00, 0.58, 0.95) * 2.8;  // pearlescent froglight
        case 81: return vec3(1.00, 0.32, 0.06) * 1.0;  // magma block
        case 82: return vec3(0.52, 0.12, 1.00) * 1.2;  // crying obsidian
        case 83: return vec3(0.70, 0.36, 1.00) * 0.7;  // amethyst buds
        case 84: return vec3(0.42, 1.00, 0.84) * 0.8;  // glow lichen
        case 85: return vec3(0.18, 0.80, 0.90) * 0.7;  // sculk
        case 86: return vec3(0.70, 0.28, 1.00) * 2.0;  // respawn anchor
        case 87: return vec3(1.00, 0.58, 0.28) * 1.2;  // candles
        case 89: return vec3(0.36, 0.90, 0.80) * 1.6;  // end portal, gateway
        case 90: return vec3(0.60, 0.90, 1.00) * 2.0;  // conduit
        case 91: return vec3(1.00, 0.74, 0.48) * 2.4;  // copper bulb
        case 92: return vec3(0.58, 1.00, 0.70) * 1.0;  // sea pickle
        case 93: return vec3(1.00, 0.58, 0.24) * 1.4;  // glow berries
        case 94: return vec3(0.30, 1.00, 0.40) * 2.0;  // copper torch and lantern (green flame)
        case 95: return vec3(0.30, 1.00, 0.35) * 0.45;  // End portal frame (its light changes colour, see floodfill)
        case 96: return vec3(1.00, 0.48, 0.18) * 1.8;  // furnace, smoker, blast furnace
        case 97: return vec3(0.40, 0.85, 1.00) * 1.4;  // trial spawner, vault (ominous: cyan)
        case 98: return vec3(1.00, 0.60, 0.25) * 1.4;  // trial spawner, vault
        case 99: return vec3(1.00, 0.07, 0.03) * 14.0;  // redstone block
    }
    return vec3(1.00, 0.60, 0.30) * 1.5;
}

// Ores: the light of the mineral, and which part of the texture is mineral and not stone (told apart by its colour).
vec3 oreColor(int id) {
    switch (id) {
        case 100: return vec3(1.00, 0.55, 0.32) * 0.55;
        case 101: return vec3(1.00, 0.42, 0.20) * 0.65;
        case 102: case 109: return vec3(1.00, 0.62, 0.12) * 0.90;
        case 103: return vec3(1.00, 0.05, 0.03) * 1.00;
        case 104: return vec3(0.08, 0.22, 1.00) * 1.10;
        case 105: return vec3(0.15, 0.90, 1.00) * 1.00;
        case 106: return vec3(0.08, 1.00, 0.28) * 0.95;
        case 107: return vec3(1.00, 0.88, 0.76) * 0.45;
    }
    return vec3(1.00, 0.42, 0.22) * 0.55;      // ancient debris
}
float oreMask(int id, vec3 c) {
    float l = maxOf(c), s = l - minOf(c);
    if (id == 109) return smoothstep(0.30, 0.42, c.g);
    if (id == 107) return smoothstep(0.38, 0.56, c.b);
    if (id == 108) return smoothstep(0.40, 0.58, l) * 0.7;
    vec2 e = id <= 101 ? vec2(0.10, 0.20) : vec2(0.17, 0.36);
    return max(smoothstep(e.x, e.y, s), smoothstep(0.80, 0.92, l));
}
vec3 oreRadiance(int id, vec3 albedoLin, float mask) { return (pow(albedoLin, vec3(1.5)) * 0.62 + oreColor(id) * 0.13) * mask * ORE_GLOW; }

// How much of an emitter's texture glows: flames and filaments only, the casing stays dark.
float emissiveMask(int id, vec3 albedo) {
    float l = maxOf(albedo), s = l - minOf(albedo);
    switch (id) {
        case 64: case 67: case 72: case 73: case 74: case 78: case 79: case 80: case 77: case 89: case ID_PORTAL: return 1.0;
        case 65: case 66: case 68: case 69: case 87: case 93: case 94: case 96: case 97: case 98: return smoothstep(0.55, 0.85, l) * smoothstep(0.05, 0.3, s + 0.1);
        case 70: return smoothstep(0.45, 0.8, albedo.r) * step(albedo.g * 1.8, albedo.r);
        case 99: return 0.25 + 0.75 * smoothstep(0.35, 0.95, albedo.r);      // all of it, the bright grains most
        case 71: case 75: case 91: return smoothstep(0.35, 0.75, l);
        case 76: return smoothstep(0.7, 0.95, l);
        case 95: return smoothstep(0.04, 0.20, albedo.g - albedo.r) * smoothstep(0.55, 0.90, albedo.g);      // the eyes
        case 81: return smoothstep(0.35, 0.7, albedo.r) * step(albedo.g * 1.6, albedo.r);
        case 82: case 83: case 84: case 85: case 86: case 90: case 92: return smoothstep(0.4, 0.8, l);
    }
    return smoothstep(0.5, 0.9, l);
}

// Built-in surface material: perceptual smoothness, F0 (dielectric reflectance) and metalness.
void builtinMaterial(int id, vec3 albedo, out float smoothness, out float f0, out float metal) {
    smoothness = 0.0; f0 = 0.04; metal = 0.0;
    float l = luminance(albedo);
    switch (id) {
        case ID_WATER: smoothness = 0.98; f0 = 0.02; break;
        case ID_ICE: case ID_PACKED_ICE: smoothness = 0.90; f0 = 0.018; break;
        case ID_GLASS: case ID_GLASS_PANE: case ID_STAINED: case ID_STAINED_PANE: case ID_TINTED: smoothness = 0.99; f0 = 0.04; break;
        case ID_SLIME: case ID_HONEY: smoothness = 0.85; f0 = 0.04; break;
        case ID_IRON: smoothness = 0.66 + 0.16 * l; metal = 1.0; break;
        case ID_GOLD: smoothness = 0.70 + 0.14 * l; metal = 1.0; break;
        case ID_COPPER: smoothness = 0.60 + 0.16 * l; metal = 1.0; break;
        case ID_COPPER_OLD: smoothness = 0.30; metal = 0.0; f0 = 0.04; break;
        case ID_NETHERITE: smoothness = 0.66; metal = 1.0; break;
        case ID_METAL_PART: smoothness = 0.60 + 0.2 * l; metal = 1.0; break;
        case ID_POLISHED: smoothness = 0.72 + 0.12 * l; f0 = 0.045; break;
        case ID_QUARTZ: smoothness = 0.80; f0 = 0.045; break;
        case ID_GEM: smoothness = 0.90; f0 = 0.17; break;
        case ID_OBSIDIAN: smoothness = 0.88; f0 = 0.05; break;
        case ID_GLAZED: smoothness = 0.90; f0 = 0.045; break;
        case ID_CONCRETE: smoothness = 0.45; f0 = 0.04; break;
        case ID_PRISMARINE: smoothness = 0.55; f0 = 0.04; break;
        case ID_SNOW: smoothness = 0.12; f0 = 0.02; break;
        case ID_SAND: smoothness = 0.05; f0 = 0.02; break;
        case ID_WET_STONE: smoothness = 0.35; f0 = 0.04; break;
        case ID_LEAVES: case ID_SPRUCE: case ID_CHERRY: case ID_BIRCH: smoothness = 0.35; f0 = 0.03; break;
    }
}

// Radiance leaving the glowing part of an emitter's surface, in the colours of its own texture.
vec3 emissiveRadiance(int id, vec3 albedoLin, float mask) {
    if (id == ID_LAVA) {
        // Molten rock: deep red crust, orange body, and only the hottest veins reach yellow.
        // (Seen directly it is drawn by lib/lava.glsl; this is its average, for reflections.)
        return vec3(0.50, 0.075, 0.006) * mask * LAVA_GLOW;
    }
    vec3 e = emitterColor(id);
    if (id == 99) e *= 0.19;                              // a strong lamp, but its grain stays visible
    return (albedoLin * length(e) * 2.4 + e * 0.35) * mask;
}

#endif
