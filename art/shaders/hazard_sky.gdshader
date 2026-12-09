shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://art/shaders/hazard_realm_light.gdshaderinc"

uniform vec3 upper_sky : source_color = vec3(0.065, 0.025, 0.13);
uniform vec3 lower_sky : source_color = vec3(0.27, 0.12, 0.41);
uniform vec3 cloud_glow : source_color = vec3(0.68, 0.43, 0.88);

varying vec3 sky_dir;

float hash_cloud(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx - 0.17) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float cloud_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	float a = mix(hash_cloud(cell), hash_cloud(cell + vec2(1.0, 0.0)), blend.x);
	float b = mix(hash_cloud(cell + vec2(0.0, 1.0)), hash_cloud(cell + 1.0), blend.x);
	return mix(a, b, blend.y);
}

void vertex() {
	sky_dir = VERTEX;
	vec3 world_pos = INV_VIEW_MATRIX[3].xyz + mat3(MODEL_MATRIX) * VERTEX;
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
}

void fragment() {
	vec3 dir = normalize(sky_dir);
	float depth = clamp(SCREEN_UV.y * 0.74 - dir.y * 0.26, 0.0, 1.0);
	vec2 point = dir.xz * 8.0 + dir.y * vec2(2.0, 5.0) + vec2(TIME * 0.045, 0.0);
	float density = cloud_noise(point) * 0.70 + cloud_noise(point * 2.75 + 13.0) * 0.30;
	vec3 base = mix(upper_sky, lower_sky, smoothstep(0.08, 0.82, depth));
	float clouds = smoothstep(0.21, 0.79, density) * smoothstep(0.21, 0.86, depth);
	ALBEDO = mix(base, cloud_glow, clouds * 0.82) * hazard_light_amount(hazard_light_edge(SCREEN_UV));
}
