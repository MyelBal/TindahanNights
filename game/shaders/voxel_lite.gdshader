shader_type spatial;
// Smooth: the voxels are flat colors with roughness 0.9, so Lambert diffuse and no specular look the same and
// cost less per pixel. render_mode cannot follow a uniform, hence a second shader (VoxelMesher.set_lite swaps it).
render_mode diffuse_lambert, specular_disabled;

#include "res://shaders/voxel_body.gdshaderinc"
