shader_type spatial;
// Light welling up out of broken ground (AbyssRupture): low jagged sheets along the cracks. UV.x is the second a place
// opens at, UV.y 0 at the ground to 1 at the top.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform float strength : hint_range(0.0, 3.0) = 1.1;
// Seconds the light takes to its full height, and to sink again.
uniform float rise_time = 0.09;
uniform float sink_time = 0.45;
// Set by the script.
uniform float age = 0.0;
uniform float calm = 1.0;

varying float level;

void vertex() {
	float since = age - UV.x;
	level = clamp(since / rise_time, 0.0, 1.0) * (1.0 - clamp((since - rise_time) / sink_time, 0.0, 1.0));
	VERTEX.y *= max(level, 0.001);
}

void fragment() {
	float up = 1.0 - UV.y;
	vec3 color = glow_color.rgb * up * up * 1.6 + core_color.rgb * pow(up, 5.0) * 0.8;
	ALBEDO = color * strength * calm * smoothstep(0.0, 0.3, level);
}
