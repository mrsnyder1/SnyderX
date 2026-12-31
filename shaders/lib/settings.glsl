// SnyderX - user settings. Every option here appears in the shader pack menu (see shaders.properties and lang/).
#ifndef SETTINGS_GLSL
#define SETTINGS_GLSL

// ---------------- Look ----------------
#define DAY_LOOK 0              // [0 1 2] 0 follows the sun, 1 always cloud kingdom (coral and gold), 2 always dragon bay (azure)
#define SUMMER 1.00             // [0.00 0.50 1.00] Anime summer around noon: deep blue sky, cloud towers, turquoise sea, sunlit green
#define VIBRANCE 1.00           // [0.00 0.25 0.50 0.75 1.00 1.25 1.50]
#define CONTRAST 1.00           // [0.80 0.90 1.00 1.10 1.20]
#define EXPOSURE_BIAS 0.0       // [-1.5 -1.0 -0.5 -0.25 0.0 0.25 0.5 1.0 1.5]
#define NIGHT_BRIGHTNESS 1.00   // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define DREAM_GLOW 1.00         // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define VIGNETTE 1.00           // [0.00 0.50 1.00 1.50]
#define SHARPEN 0.50            // [0.00 0.25 0.50 0.75 1.00]
#define PAINTERLY 0             // [0 1 2] Brush strokes: 0 off, 1 soft, 2 strong
#define TAA                     // Temporal anti-aliasing (also smooths the clouds)

// ---------------- Sky ----------------
#define CLOUDS 1                // [0 1]
#define CLOUD_COVER 0.50        // [0.20 0.30 0.40 0.50 0.60 0.70 0.80]
#define CLOUD_STEPS 96          // [48 64 96 128 160]
#define CLOUD_SPEED 1.00        // [0.00 0.50 1.00 2.00 4.00]
#define CLOUD_SEA 1             // [0 1 2] 0 off, 1 beyond the edge of the land, 2 close by, filling the valleys
#define CLOUD_COLORS 1.00       // [0.00 0.50 1.00 1.50] Iridescent colours in the clouds
#define END_SKY 1               // [0 1] Sky of the End: 0 violet nebula, 1 streams of stars
#define END_COLOR 0             // [0 1 2 3 4 5 6] 0 all colours in turn, 1 emerald, 2 gold, 3 rose, 4 violet, 5 sapphire, 6 emerald to gold and back
#define END_CYCLE 40            // [12 20 30 40 60 120 300] Seconds for one turn of the colours
#define END_FLOW 1.0            // [0.0 0.25 0.5 0.75 1.0 1.5 2.0 3.0] Speed of the falling stars
#define DAY_SKY 0               // [0 1] 0 painted sky, 1 an ocean full of life above the world
#define SKY_LIFE 2              // [0 1 2] Animals in the ocean sky: 0 none, 1 large animals, 2 with schools of fish
#define SKY_CAUSTICS 1.00       // [0.00 0.50 1.00 1.50] Moving light of the ocean sky on the ground
#define NIGHT_SKY 2             // [0 1 2] 0 painted Milky Way, 1 blazing galaxy with nebulae, aurora and a golden moon, 2 spiral galaxies
#define AURORA 1.00             // [0.00 0.50 1.00 1.50 2.00] Northern lights: around midnight in cold biomes, and in the galaxy sky
#define STARS 1.00              // [0.00 0.50 1.00 1.50 2.00]
#define MILKY_WAY 1.00          // [0.00 0.50 1.00 1.50 2.00]
#define MOON_SIZE 1.00          // [0.50 1.00 1.50 2.00 3.00]

// ---------------- Magic ----------------
#define DARK_FOREST 1.00        // [0.00 0.50 0.75 1.00 1.25 1.50] Moonlit mist in dark forests: wisps, glowing moss flowers, embers
#define JUNGLE 1.00             // [0.00 0.50 0.75 1.00 1.25 1.50] Jungles: shafts of sunlight in teal mist, moss, golden sparks
#define LAVA_GLOW 1.00          // [0.50 0.75 1.00 1.25 1.50 2.00] Brightness of the cracks in lava
#define LIVING_GLOW 1.00        // [0.00 0.50 1.00 1.50 2.00] Flowers, mushrooms, mooshrooms and fish glow in the dark
#define FLOWER_GLOW 1.00        // [0.00 0.25 0.50 0.75 1.00 1.50] Flowers glow in the dark (on top of Glowing Life)
#define ORE_GLOW 1.00           // [0.00 0.50 0.75 1.00 1.50 2.00 3.00] The mineral in ores glows
#define SEA_GLOW 1.00           // [0.00 0.50 1.00 1.50 2.00] Glowing sea floor and drifting lights under water
#define NIGHT_SEA 1             // [0 1] Dark blue-green sea at night, so its lights stand out
#define GLOW_SURF 1.00          // [0.00 0.50 1.00 1.50 2.00] Glowing surf at night
#define BOAT_WAKE 1.00          // [0.00 0.50 0.75 1.00 1.25 1.50 2.00] Waves and foam that boats make
#define SELECTION 1             // [0 1 2] Frame around the block you look at: 0 black, 1 bright, 2 rainbow
#define SURF_FOAM 1.00          // [0.00 0.50 1.00 1.50] Foam along the shore
#define FAIRY_LIGHTS 1.00       // [0.00 0.50 1.00 1.50 2.00] Coloured sparkles on snow and trees at night
#define MOTES 1.00              // [0.00 0.50 1.00 1.50 2.00] Floating lights in the air
#define WATER_GLITTER 1.00      // [0.00 0.50 1.00 1.50 2.00]
#define BLOSSOM 1               // [0 1 2] Crimson trees: 0 off, 1 birches, 2 all but spruces
#define WAVING                  // Leaves and grass move in the wind

// ---------------- Lighting ----------------
#define SUN_STRENGTH 1.00       // [0.50 0.75 1.00 1.25 1.50]
#define MOON_STRENGTH 1.00      // [0.25 0.50 1.00 1.50 2.00 3.00]
#define BLOCKLIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define COLORED_LIGHT           // Coloured light from glowing blocks spreads through the world
#define SHADOW_SOFTNESS 1.00    // [0.00 0.50 1.00 1.50 2.00 3.00]
#define AMBIENT_OCCLUSION 1.00  // [0.00 0.50 1.00]
#define CONTACT_SHADE           // Soft shade where things meet
#define FOLIAGE_SHADE 1.00      // [0.00 0.50 0.75 1.00 1.25 1.50] Shade inside leaves and at the roots of plants
#define TEXTURE_DEPTH 1.00      // [0.00 0.50 0.75 1.00 1.25 1.50 2.00] Contrast and relief of block textures

// ---------------- Air ----------------
#define DISTANT_HAZE 0.00       // [0.00 0.15 0.30 0.50 0.75 1.00] How much far land of the Overworld fades into the air
#define FOG_DENSITY 1.00        // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define LAMP_HAZE 1.00          // [0.00 0.50 1.00 1.50 2.00 3.00]
#define LIGHT_SHAFTS 1.00       // [0.00 0.50 1.00 1.50 2.00]
#define FOG_STEPS 20            // [12 16 20 28 40]

// ---------------- Materials ----------------
#define GLASS_FRAMES 0          // [0 1]
#define REFLECTIONS 1           // [0 1]
#define VOXEL_REFLECTIONS       // Reflections of what is off screen, traced through the voxel world
#define REFLECTION_STEPS 32     // [16 24 32 48]
#define RAIN_PUDDLES 1.00       // [0.00 0.50 1.00 1.50]
#define PBR_PACK 1              // [0 1]
#define WATER_WAVES 1.00        // [0.00 0.50 1.00 1.50 2.00]

// ---------------- Performance ----------------
#define VOXEL_SIZE 192          // [128 192 256]

#if VOXEL_SIZE == 128
    #define VOXEL_W 128
    #define VOXEL_H 64
#elif VOXEL_SIZE == 256
    #define VOXEL_W 256
    #define VOXEL_H 128
#else
    #define VOXEL_W 192
    #define VOXEL_H 96
#endif

#endif
