shader_type spatial;
// The dragon's own fire on the ground: deep red, long slow tongues over charred earth.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float radius = 1.0;
uniform float fade = 1.0;
varying vec2 spot;
varying vec2 place;
void vertex() {
	spot = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;  // patches side by side burn as one
}
void fragment() {
	vec2 q = place * 0.13;
	float swell = texture(noise_map, q + vec2(TIME * 0.02, 0.0)).r;
	float a = texture(noise_map, q * 1.9 + swell * 0.3 - vec2(0.0, TIME * 0.07)).r;
	float b = texture(noise_map, q * 4.3 - swell * 0.4 + vec2(TIME * 0.05, -TIME * 0.12)).r;
	float body = a * 0.65 + b * 0.35;
	float tongue = pow(clamp(1.0 - abs(body - 0.5) * 5.0, 0.0, 1.0), 1.6);
	float inside = 1.0 - smoothstep(0.6, 0.86, length(spot) / radius + (b - 0.5) * 0.55);
	vec3 fire = mix(vec3(0.07, 0.003, 0.003), vec3(0.5, 0.012, 0.006), smoothstep(0.25, 0.6, body));
	fire = mix(fire, vec3(0.95, 0.075, 0.012), tongue);
	fire = mix(fire, vec3(1.0, 0.34, 0.06), smoothstep(0.78, 1.0, tongue) * smoothstep(0.45, 0.8, b));
	ALBEDO = fire;
	ALPHA = inside * fade * 0.96;
}
