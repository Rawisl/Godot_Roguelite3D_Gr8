shader_type spatial;
// The ward Eclipse leaves round the commander, what is left of the eclipse: a sphere almost clear in the middle
// and bright at its rim, with curved lines of gold running over it. A blow sends a ripple out from where it
// struck (`hit_dir`, in the sphere's own space) as `hit_age` runs 0 to 1. `fade` brings it in and out,
// `charge` (0 to 1) makes it brighter; game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 ring_color : source_color = vec4(1.0, 0.71, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);
uniform float hit_age = 1.0;
uniform float game_time = 0.0;

varying vec3 v_at;

void vertex() {
	v_at = normalize(VERTEX);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float turn = atan(v_at.z, v_at.x + 0.00001);
	float far = acos(clamp(dot(v_at, normalize(hit_dir)), -1.0, 1.0));
	float struck = 1.0 - clamp(hit_age, 0.0, 1.0);
	// The lines bend toward the point that was struck while the ripple lasts.
	float bent = turn + v_at.y * 2.2 - game_time * 1.4 + sin(far * 5.0) * struck * 1.5;
	float lines = pow(0.5 + 0.5 * cos(bent * 3.0), 40.0) + pow(0.5 + 0.5 * cos((turn - v_at.y * 3.0 + game_time) * 2.0), 60.0);
	float ripple = (exp(-pow((far - hit_age * 3.2) / 0.18, 2.0)) + exp(-far * far * 9.0)) * struck;
	vec3 col = mix(ring_color.rgb, core_color.rgb, rim) * (rim * (0.6 + 0.6 * charge) + lines * (0.12 + rim * 0.6));
	col += core_color.rgb * ripple * 1.2;
	ALBEDO = col * fade;
	ALPHA = 1.0;
}
