// River and lake water for the realistic style. The body is in
// river_water.gdshaderinc.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/water/river_water.gdshaderinc"
