shader_type spatial;
// The aura of a Blade Rain sword, drawn on a quad bigger than the sword's own (pad times) over it:
// a thin glow round the whole outline that is stronger at the point and the hilt, a brighter band
// along the cutting edges inside, and streaks of energy that run from the hilt to the point and fade
// away. Added to what is behind. SkillAreaFx sets the colours, game_time, charge and fade.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

#include "res://art/shaders/skill_sword_shape.gdshaderinc"

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 glow_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.97, 1.0, 1.0);
// How many times the sword's own quad this one is.
uniform float pad = 1.5;
// Reach of the outer glow in the sword's own UV, its strength, and the extra at the point and hilt.
uniform float halo_width = 0.07;
uniform float halo_strength = 0.9;
uniform float tip_boost = 1.2;
uniform float hilt_boost = 0.8;
// Strength of the brighter band along the edges inside the outline.
uniform float edge_strength = 0.6;
// Energy streaks: speed (blade lengths a second), strength and a per-sword offset.
uniform float flow_speed = 0.9;
uniform float flow_strength = 0.9;
uniform float seed = 0.0;
uniform float game_time = 0.0;
uniform float charge = 0.0;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced.
uniform float flicker = 1.0;
// Above this world height nothing is drawn (while a sword comes out of its portal).
uniform float clip_y = 100000.0;

varying float world_y;

float lane_hash(float n) {
	return fract(sin(n * 91.3 + seed * 17.7) * 43758.5453);
}

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y > clip_y) {
		discard;
	}
	vec2 uv = (UV - 0.5) * pad + 0.5;
	float d = sword_shape(uv);
	float v = 1.0 - uv.y;
	float inside = 1.0 - smoothstep(-0.005, 0.005, d);
	float ends = 1.0 + tip_boost * exp(-pow(v / 0.12, 2.0))
		+ hilt_boost * exp(-pow((v - (guard_end + grip_end) * 0.5) / 0.1, 2.0));
	float halo = exp(-max(d, 0.0) / max(halo_width, 0.001)) * (1.0 - inside) * ends * halo_strength;
	float rim = inside * (1.0 - smoothstep(-0.07, -0.01, d)) * edge_strength;
	float on_blade = inside * step(0.0, v) * step(v, blade_end);
	float vb = v / max(blade_end, 0.001);
	float half_w = max(blade_half * clamp(v / max(point_len, 0.001), 0.0, 1.0), 0.01);
	float across = clamp((uv.x - 0.5) / half_w * 0.5 + 0.5, 0.0, 1.0) * 4.0;
	float lane = floor(min(across, 3.999));
	float h = lane_hash(lane);
	float line = 1.0 - smoothstep(0.05, 0.22, abs(fract(across) - 0.5));
	float phase = fract(vb * 1.6 + game_time * flow_speed * (0.7 + 0.6 * h) + h * 7.0);
	float streak = pow(1.0 - phase, 4.0) * smoothstep(0.0, 0.03, phase) * line;
	float sheen = 0.5 + 0.5 * sin((vb - game_time * flow_speed) * TAU * 1.5);
	float flow = (streak * flow_strength + sheen * 0.12) * on_blade;
	vec3 colour = glow_color.rgb * (halo + rim) + core_color.rgb * flow;
	colour *= 1.0 + charge * 0.8;
	ALBEDO = clamp(colour * fade * mix(0.6, 1.0, flicker), vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
