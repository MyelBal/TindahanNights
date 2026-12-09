shader_type spatial;
// voxel_lite.gdshader with the `flash` instance uniform: only for models that flash when hit (VoxelMesher.SHADER_FULL_FLASH).
render_mode diffuse_lambert, specular_disabled;

#define FLASH
#include "res://shaders/voxel_body.gdshaderinc"
