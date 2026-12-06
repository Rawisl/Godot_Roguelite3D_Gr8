shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 fire_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform float elapsed = 0.0;
uniform float radius = 0.86;
varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	vec2 point = local_xz;
	float angle = atan(point.y, point.x);
	float flicker = sin(angle * 17.0 + elapsed * 8.0) * sin(angle * 9.0 - elapsed * 5.0);
	float edge = length(point) - radius + flicker * 0.035;
	float fire = 0.6 + 0.4 * sin(angle * 31.0 - elapsed * 7.0);
	float core = 1.0 - smoothstep(0.018, 0.060, abs(edge));
	float glow = exp(-abs(edge) * 11.0);
	float tongues = exp(-abs(edge - fire * 0.13) * 28.0) * pow(fire, 3.0);
	ALBEDO = mix(fire_color.rgb, vec3(1.0, 0.92, 0.81), core * 0.18);
	ALPHA = clamp(core * 0.86 + glow * 0.35 + tongues * 0.63, 0.0, 1.0);
}
