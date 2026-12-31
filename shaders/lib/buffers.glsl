// SnyderX - render targets.
// colortex0  lit scene (HDR)                      colortex5  fog (half resolution)
// colortex1  albedo, ambient occlusion            colortex6  temporal anti-aliasing history and result
// colortex2  normal, block light, sky light       colortex7  glow (half resolution)
// colortex3  smoothness, F0, emission, id         colortex8  clouds (half resolution), colortex9 their distance and how open the sky is
// colortex4  lit opaque scene, seen through water and glass
/*
const int colortex0Format = R11F_G11F_B10F;
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA16;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = R11F_G11F_B10F;
const int colortex7Format = R11F_G11F_B10F;
const int colortex8Format = RGBA16F;
const int colortex9Format = RG16F;
const int colortex10Format = R11F_G11F_B10F;
const bool shadowHardwareFiltering0 = true;
const bool shadowHardwareFiltering1 = true;
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 1.0);
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const bool colortex4Clear = false;
const bool colortex5Clear = false;
const bool colortex6Clear = false;
const bool colortex7Clear = false;
const bool colortex8Clear = false;
const bool colortex9Clear = false;
const bool colortex10Clear = false;
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 4.0;
const float wetnessHalflife = 300.0;
const float drynessHalflife = 600.0;
const float centerDepthHalflife = 2.0;
*/
