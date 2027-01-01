shader_type spatial;
// The ring at the feet of a unit under the blood moon: a dark patch with a red rim of flames licking outward, so the
// aura reads from above. Torn and moving, unlike the clean circles that warn of an attack.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.02, 0.0, 0.01, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.04, 0.1, 1.0);
uniform float glow : hint_range(0.0, 8.0) = 2.0;
uniform float core_strength : hint_range(0.0, 1.0) = 0.75;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.95;
// Times the width of the unit's own aura.
uniform float size_mult = 1.6;
// Metres above the feet, so it does not flicker against the ground.
uniform float lift = 0.06;
uniform float spin_speed = 0.9;

varying flat float seed;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_cell = fract(at);
	vec2 weight = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), weight.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), weight.x), weight.y);
}

void vertex() {
	seed = float(INSTANCE_ID) * 3.17;
	VERTEX.xz *= size_mult;
	VERTEX.y += lift;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float angle = atan(at.y, at.x) + TIME * spin_speed;
	// Read round a circle, so there is no seam.
	vec2 round = vec2(cos(angle), sin(angle)) * 3.5 + vec2(seed, TIME * 1.4);
	float tongue = noise(round);
	float outer = 0.64 + tongue * tongue * 0.42;
	float rim = smoothstep(0.46, 0.62, far) * (1.0 - smoothstep(outer - 0.08, outer, far));
	float patch_in = 1.0 - smoothstep(0.4, 0.6, far);
	ALBEDO = mix(core_color.rgb, edge_color.rgb * glow, rim);
	ALPHA = max(rim * edge_strength, patch_in * core_strength);
}
