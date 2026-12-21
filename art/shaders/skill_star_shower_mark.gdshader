shader_type spatial;
// The mark Star Shower lays on the ground where a star will land: one flat quad per mark (a MultiMesh of unit quads,
// scaled to 2 * half metres) with a thin line whose outer edge is exactly `radius` metres out, the radius that star
// hits. The per-instance data is INSTANCE_CUSTOM = (progress, fade, half, radius): progress 0 to 1 fills the disc
// inside the line from the centre outward to the line by the moment of landing, so the mark reads as filling up;
// fade dims the whole mark. A mark is a thin star-gold line, never a red one. game_time comes from the effect, so
// it holds on Pause; `flicker` 0 (Reduce flashing) keeps the pulse still.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 line_color : source_color = vec4(1.0, 0.82, 0.34, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 night_color : source_color = vec4(0.1, 0.16, 0.42, 1.0);
uniform float line_m = 0.07;
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.28;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying vec4 v_data;

void vertex() {
	v_data = INSTANCE_CUSTOM;
}

void fragment() {
	float progress = v_data.x;
	float fade = v_data.y;
	float half_m = v_data.z;
	float radius = v_data.w;
	float d = length(UV * 2.0 - 1.0) * half_m;
	float inside = radius - d;
	float line = smoothstep(-0.01, 0.0, inside) * (1.0 - smoothstep(line_m - 0.01, line_m, inside));
	float reach = progress * radius;
	float disc = (1.0 - smoothstep(reach - 0.06, reach, d)) * step(0.0, inside) * (1.0 - line);
	float pulse = 1.0 + 0.15 * sin(game_time * 7.0) * flicker;
	vec3 col = mix(night_color.rgb, line_color.rgb, 0.45 + 0.55 * progress);
	col = mix(col, line_color.rgb, line);
	col = mix(col, core_color.rgb, line * progress * 0.55);
	ALBEDO = col * pulse;
	ALPHA = clamp(line * mix(0.55, 0.95, progress) + disc * fill_alpha * (0.4 + 0.6 * progress), 0.0, 1.0) * fade;
}
