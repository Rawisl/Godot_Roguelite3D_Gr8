// Toon shading for a unit that is only partly visible (the Assassin): opacity and glow.
// The body is toon_family.gdshaderinc, shared by the whole toon family.
shader_type spatial;
render_mode cull_disabled;

#define TOON_FADES
#include "res://art/shaders/toon_family.gdshaderinc"
