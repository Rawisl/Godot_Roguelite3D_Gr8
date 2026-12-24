shader_type spatial;
// Heat that shoots up out of a crack (IronVents): tongues that stand upright and turn to the camera, eaten by noise from
// the top. INSTANCE_CUSTOM.x is its age, 0 to 1, y a number of its own, z how white it is.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform float strength = 1.0;

varying float age;
varying float own;
varying float white;

void vertex() {
	age = INSTANCE_CUSTOM.x;
	own = INSTANCE_CUSTOM.y;
	white = INSTANCE_CUSTOM.z;
	// Upright along its own y, its breadth across the way the camera looks.
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 look = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 side = normalize(cross(up, look)) * length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x + up * (VERTEX.y + 0.5);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = abs(UV.x - 0.5) * 2.0;
	vec2 at = vec2(UV.x * 0.5 + own * 5.3, up * 0.45 * -1.0 + age * 0.75 + own * 2.1);
	float torn = texture(noise_texture, at).g * 0.6 + texture(noise_texture, at * 2.3 + 0.3).r * 0.4;
	float shape = 1.0 - across * mix(1.0, 2.4, up) - up * up * 0.75;
	float left = shape + (torn - 0.5) * 1.1 - age * 1.15;
	float hot = clamp(left * 1.7, 0.0, 1.0);
	vec3 color = glow_color.rgb * hot + core_color.rgb * pow(hot, 3.0) * (0.35 + white);
	ALBEDO = color * strength;
	ALPHA = smoothstep(0.0, 0.25, left) * (1.0 - age * age) * smoothstep(0.0, 0.14, up);
}
