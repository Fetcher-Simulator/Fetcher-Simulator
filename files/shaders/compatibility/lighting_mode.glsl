// Preview and other passes without the scene override use the material's usual mode.
#ifndef FORCE_PER_PIXEL_LIGHTING
#define FORCE_PER_PIXEL_LIGHTING 1
#endif

#define PER_PIXEL_LIGHTING (@normalMap || @specularMap || (@forcePPL && FORCE_PER_PIXEL_LIGHTING))
