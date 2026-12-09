shader_type spatial;
// voxel.gdshader with the `flash` instance uniform: only for models that flash when hit (VoxelMesher.SHADER_FULL_FLASH).
render_mode diffuse_burley, specular_schlick_ggx;

#define FLASH
#include "res://shaders/voxel_body.gdshaderinc"
