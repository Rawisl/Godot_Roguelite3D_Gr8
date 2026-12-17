// Toon shading that tints only a unit's clothing and gear (cloth_color); the bones keep their
// own colour. The body is toon_family.gdshaderinc, shared by the whole toon family.
shader_type spatial;
render_mode cull_disabled;

#include "res://art/shaders/toon_family.gdshaderinc"
