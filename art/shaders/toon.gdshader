// Toon / cel shading dùng chung cho nhân vật, quân địch, fortress, môi trường.
// Thân shader nằm trong toon_family.gdshaderinc, dùng chung với toon_dither, toon_stealth,
// toon_cloth_tint và hazard_floating_rock để cả họ biên dịch thành một chương trình.
shader_type spatial;
render_mode cull_disabled;

#include "res://art/shaders/toon_family.gdshaderinc"
