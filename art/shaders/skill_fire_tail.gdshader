shader_type spatial;
// The flame trailing behind a fire orb, on a flat strip. UV.y is 0 at the orb and 1 at the tip of
// the tail; the strip narrows and dims toward the tip and its edge licks about.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.9, 0.55, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float game_time = 0.0;
uniform float flicker = 1.0;
uniform float fade = 1.0;

void fragment() {
	float v = UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float lick = sin(v * 14.0 - game_time * 18.0) * 0.12 * flicker * v;
	float half_width = 1.0 - v * 0.85;
	float d = abs(x + lick) / max(half_width, 0.05);
	float body = smoothstep(1.0, 0.2, d);
	float a = body * pow(1.0 - v, 1.4) * 0.85 * fade;
	ALBEDO = mix(rim_color.rgb, core_color.rgb, (1.0 - v) * smoothstep(0.7, 0.0, d)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
