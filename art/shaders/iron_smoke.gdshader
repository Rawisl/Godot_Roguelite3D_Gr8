shader_type spatial;
// Smoke and dust off iron and broken ground (IronDust): puffs that face the camera, torn by noise, shaded from above, that
// thin away from their rims inward. With heat they burn inside at first. COLOR is the particle's own.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
// How much fire is in it, and how long for as a share of its life.
uniform float heat : hint_range(0.0, 1.5) = 0.0;
uniform float burns : hint_range(0.05, 1.0) = 0.35;
uniform float density : hint_range(0.0, 1.0) = 0.62;

varying float phase;
varying float own;

void vertex() {
	phase = INSTANCE_CUSTOM.y;
	own = fract(INSTANCE_CUSTOM.z * 7.13 + 0.17);
	float turn = own * 6.2831853 + phase * (own - 0.5) * 1.6;
	mat4 facing = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = VERTEX.xy * size;
	corner = vec2(corner.x * cos(turn) - corner.y * sin(turn), corner.x * sin(turn) + corner.y * cos(turn));
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	// Drawn a little toward the camera, so that the ground does not cut it off in a line.
	VERTEX = vec3(corner, size * 0.55);
}

float thick(vec2 p) {
	vec2 at = p * 0.17 + vec2(own * 3.7, own * 9.1);
	float big = texture(noise_texture, at + vec2(0.0, phase * 0.05)).r;
	float fine = texture(noise_texture, at * 2.1 - vec2(phase * 0.06)).g;
	return (1.0 - dot(p, p)) * 0.95 + big * 0.8 + fine * 0.24 - 0.6;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float body = thick(p);
	// Worn away as it ages.
	float left = body - phase * phase * 0.95 - (1.0 - smoothstep(0.0, 0.12, phase)) * 0.25;
	float alpha = smoothstep(0.0, 0.75, left) * density * (1.0 - smoothstep(0.55, 1.0, phase));
	if (alpha < 0.01) {
		discard;
	}
	// Lit where it bulges toward the light, whichever way the puff is turned.
	float lit = clamp((body - thick(p + vec2(-0.2, -0.26))) * 1.1 + 0.5, 0.0, 1.0);
	vec3 color = COLOR.rgb * mix(0.4, 1.3, lit);
	float fire = heat * (1.0 - smoothstep(0.0, burns, phase)) * smoothstep(0.1, 0.9, left);
	color = mix(color, glow_color.rgb, clamp(fire * 1.4, 0.0, 1.0));
	color = mix(color, core_color.rgb, clamp(fire * 1.5 - 0.75, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(alpha * COLOR.a * (1.0 + fire), 0.0, 1.0);
}
