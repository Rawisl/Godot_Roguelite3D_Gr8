shader_type spatial;
// The flat shade of a dragon's head that slips ahead of it (UmbraShade): UV.y is 0 in its middle and 1 at its rim.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 fill_color : source_color = vec4(0.02, 0.012, 0.05, 0.92);
uniform vec4 rim_color : source_color = vec4(0.6, 0.25, 1.0, 0.75);
// Set by the script.
uniform float fade = 1.0;
uniform float clock = 0.0;

varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
	// Its edge crawls: it lies on no body.
	VERTEX.x *= 1.0 + 0.05 * sin(VERTEX.z * 5.0 - clock * 14.0);
}

void fragment() {
	float lump = texture(smoke_tex, ground * 0.2 - vec2(0.0, clock * 0.35)).r;
	float left = 1.12 - UV.y + (lump - 0.65) * 0.7;
	float rim = 1.0 - smoothstep(0.1, 0.34, left);
	ALBEDO = mix(fill_color.rgb, rim_color.rgb, rim);
	ALPHA = mix(fill_color.a, rim_color.a, rim) * fade * smoothstep(0.0, 0.16, left);
}
