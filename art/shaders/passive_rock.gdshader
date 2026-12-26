shader_type spatial;
// The slabs Aftershock throws up: rough rock under the light of the map, split by seams that glow like lava low down and cool as
// their heat goes.
render_mode cull_back, specular_disabled;

uniform vec4 rock_color : source_color = vec4(0.3, 0.23, 0.19, 1.0);
uniform vec4 top_color : source_color = vec4(0.46, 0.37, 0.29, 1.0);
uniform vec4 lava_color : source_color = vec4(1.0, 0.38, 0.06, 1.0);
uniform vec4 lava_hot : source_color = vec4(1.0, 0.85, 0.4, 1.0);
uniform sampler2D marks : filter_linear_mipmap, repeat_enable;
// Drawn from a PassiveBatch: INSTANCE_CUSTOM z is the heat of each slab, 1 fresh to 0 cold.
varying vec3 v_local;
varying float v_heat;

void vertex() {
	v_local = VERTEX;
	v_heat = INSTANCE_CUSTOM.z;
}

void fragment() {
	float seam = texture(marks, v_local.xy * 0.7 + v_local.z * 0.37).r;
	float up = clamp(v_local.y * 0.7 + 0.45, 0.0, 1.0);
	ALBEDO = mix(rock_color.rgb, top_color.rgb, up) * (0.75 + 0.35 * texture(marks, v_local.zy * 1.3).r);
	ROUGHNESS = 1.0;
	float hot = smoothstep(0.45, 0.85, seam) * clamp(1.15 - up, 0.0, 1.0) * v_heat + smoothstep(0.35, 0.0, up) * v_heat * 0.6;
	EMISSION = mix(lava_color.rgb, lava_hot.rgb, hot * hot) * hot * 1.6;
}
