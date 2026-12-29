// Toon shader có dither xuyên thấu (dither_alpha), dùng cho vật trong nhóm occluder (tower) và
// model chỉ huy. Thân shader nằm trong toon_family.gdshaderinc, dùng chung cả họ toon.
shader_type spatial;
render_mode cull_disabled;

#define TOON_FADES
#include "res://art/shaders/toon_family.gdshaderinc"
