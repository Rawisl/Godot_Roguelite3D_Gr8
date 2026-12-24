shader_type spatial;
// One puff of smoke or dust (AbyssSparks in a soft look): it rolls, is lit from above and is eaten away from its
// thin places. The particle's own colour is the smoke's; its ramp says how much of it is left.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

// Width against the size of the particle, how much of the noise there is on one puff, and how hard its light is.
uniform float size = 1.75;
uniform float detail = 0.36;
uniform float relief : hint_range(0.0, 4.0) = 1.6;
uniform float density : hint_range(0.0, 1.0) = 0.8;

varying flat float own;
varying flat float age;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	own = chance_of(floor(INSTANCE_CUSTOM.z * 977.0) + float(INSTANCE_ID) * 3.7);
	float wide = length(MODEL_MATRIX[0].xyz) * size;
	float turn = own * 6.2831853 + (own - 0.5) * age * 1.6;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(at * wide, 0.0);
}

float thick_at(vec2 p) {
	vec2 q = p * detail + vec2(own * 7.3, own * 3.9);
	return puff(q + vec2(0.0, age * 0.1)) * 0.6 + billow(q * 1.7 - vec2(age * 0.12, 0.0)) * 0.4;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float thick = thick_at(p * 0.5);
	float cover = 1.0 - r * r * 1.05 + (thick - 0.55) * 1.3 - age * 0.75;
	float seen = smoothstep(0.0, 0.55, cover) * (1.0 - smoothstep(0.8, 1.0, r));
	// The card is turned: where up is on it.
	float turn = own * 6.2831853 + (own - 0.5) * age * 1.6;
	vec2 up = vec2(sin(turn), -cos(turn));
	float slope = thick - thick_at(p * 0.5 + up * 0.07);
	float light = clamp(0.5 + slope * relief * 2.0 + dot(p, up) * 0.32, 0.0, 1.0);
	vec3 color = COLOR.rgb * mix(0.45, 1.75, light);
	float a = seen * COLOR.a * density;
	ALBEDO = color * a;
	ALPHA = a;
}
