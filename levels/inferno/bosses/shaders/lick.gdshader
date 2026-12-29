shader_type spatial;
// A lick of fire: a sheet turned to the camera, torn by rising noise and eaten away as it ages (the
// alpha of its colour). Hot where it is whole, red where it is nearly gone.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float heat = 1.0;
uniform float cover = 0.35;
varying flat float own;
void vertex() {
	own = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 across = INV_VIEW_MATRIX[0].xyz;
	vec3 up = normalize(mix(INV_VIEW_MATRIX[1].xyz, vec3(0.0, 1.0, 0.0), 0.6));
	vec3 at = MODEL_MATRIX[3].xyz + across * VERTEX.x * size.x + up * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float high = 1.0 - UV.y;
	vec2 spot = vec2(UV.x * 0.3 + own * 7.0, UV.y * 0.22 + own * 3.0 + TIME * 0.55);
	float torn = texture(noise_map, spot).r * 0.6 + texture(noise_map, spot * 2.3 + own).r * 0.4;
	float x = (UV.x * 2.0 - 1.0) + (torn - 0.5) * 1.5 * high + (own - 0.5) * 0.9 * high * high;
	float wide = 0.85 * pow(high + 0.02, 0.35) * pow(1.0 - high, 0.6) * 1.35;
	float body = 1.0 - abs(x) / max(wide, 0.02);
	float left = body * 1.2 - torn * 0.9 - (1.0 - COLOR.a) * 0.75 + 0.22;
	float seen = smoothstep(0.0, 0.22, left) * smoothstep(0.0, 0.3, high + (torn - 0.5) * 0.3) * smoothstep(0.0, 0.25, COLOR.a);
	float hot = clamp(left * 1.25 * heat + (COLOR.a - 0.5) * 0.35 - high * 0.25, 0.0, 1.0);
	vec3 fire = mix(vec3(0.55, 0.03, 0.0), vec3(1.0, 0.27, 0.02), smoothstep(0.0, 0.35, hot));
	fire = mix(fire, vec3(1.0, 0.66, 0.14), smoothstep(0.35, 0.7, hot));
	fire = mix(fire, vec3(1.0, 0.95, 0.68), smoothstep(0.75, 1.0, hot));
	ALBEDO = fire * seen;
	ALPHA = seen * mix(cover, 0.9, hot);
}
