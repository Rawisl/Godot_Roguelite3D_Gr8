shader_type spatial;
// One flame of the lord's ring of fire (lord_flames.gd): a quad on its foot, turned to the camera.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform vec4 ink_color : source_color = vec4(0.06, 0.01, 0.09, 1.0);
uniform float speed = 5.0;
// Set by the script: 0 to 1 as it rises, and game seconds.
uniform float rise = 1.0;
uniform float clock = 0.0;

varying float own;

void vertex() {
	own = float(INSTANCE_ID) * 2.4;
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz);
	vec3 at = foot + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + up * (VERTEX.y + 0.5) * rise) * tall;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float h = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0 + 0.3 * h * sin(clock * speed + own - h * 3.0);
	float wide = 0.75 * pow(1.0 - h, 0.7) * smoothstep(-0.25, 0.2, h) * (0.85 + 0.15 * sin(clock * speed * 1.7 + own * 3.0));
	float off = abs(x) / max(wide, 0.001);
	float body = 1.0 - smoothstep(0.8, 1.0, off);
	vec3 color = mix(glow_color.rgb, ink_color.rgb, smoothstep(0.4, 0.95, max(off, h * 0.9)));
	ALBEDO = mix(color, core_color.rgb, (1.0 - smoothstep(0.0, 0.45, off)) * (1.0 - smoothstep(0.1, 0.5, h)));
	ALPHA = body * smoothstep(0.0, 0.1, rise);
}
