shader_type spatial;
// A solid shadow of a unit: one dark mass with a lit rim, no layers showing through each other.
// dissolve (0..1) eats it away in blocks from the ground up, like smoke coming off.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 body_color : source_color = vec4(0.16, 0.1, 0.28, 1.0);
uniform vec4 rim_color : source_color = vec4(0.75, 0.2, 0.35, 1.0);
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;
uniform float block_size = 0.12;
// World height the dissolve has to climb.
uniform float height = 2.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grain = hash(floor(world_pos / block_size));
	float gone = dissolve * 1.6 - clamp(world_pos.y / height, 0.0, 1.0) * 0.6;
	if (grain < gone) {
		discard;
	}
	float rim = step(1.0 - rim_width, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	ALBEDO = mix(body_color.rgb, rim_color.rgb, rim);
}
