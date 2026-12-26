shader_type spatial;
// The soft dark spot under a unit that casts no real shadow (UnitShadows). One quad per unit, all drawn at once.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.6;
// Share of the radius that stays fully dark before the edge begins to fade.
uniform float core : hint_range(0.0, 0.9) = 0.35;

void fragment() {
	float out_from_middle = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = strength * (1.0 - smoothstep(core, 1.0, out_from_middle));
}
