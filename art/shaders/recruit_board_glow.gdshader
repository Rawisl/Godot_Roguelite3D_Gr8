shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Light around the quest board of the tavern: a rim along its frame that fades outwards and breathes. The middle is
// left clear for the sheets. Sizes are metres on a quad that is quad_size big.

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.28);
// 0 is off; AllyStage raises it while the board is pointed at.
uniform float strength = 1.0;
uniform vec2 quad_size = vec2(3.4, 2.8);
uniform vec2 half_size = vec2(1.08, 0.74);
uniform float corner = 0.08;
uniform float rim_width = 0.035;
uniform float halo_width = 0.42;
uniform float halo_strength : hint_range(0.0, 2.0) = 0.6;
uniform float breath_speed = 2.6;
uniform float breath_depth : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 at = abs((UV - 0.5) * quad_size) - half_size + corner;
	float away = length(max(at, 0.0)) + min(max(at.x, at.y), 0.0) - corner;
	float rim = 1.0 - smoothstep(0.0, rim_width, abs(away));
	float halo = pow(1.0 - clamp(away / halo_width, 0.0, 1.0), 2.0) * smoothstep(-rim_width, 0.0, away);
	float breath = 1.0 - breath_depth * (0.5 + 0.5 * sin(TIME * breath_speed));
	ALBEDO = color * (rim + halo * halo_strength) * strength * breath;
}
