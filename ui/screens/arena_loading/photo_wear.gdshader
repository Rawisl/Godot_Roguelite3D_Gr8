shader_type canvas_item;
render_mode unshaded;

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float edge_wear(float along, float across, float seed) {
	float chips = grain(vec2(floor(along * 128.0), seed));
	float fibers = grain(vec2(floor(along * 730.0), seed));
	float notch = pow(max(0.0, sin(along * 52.0 + seed) * sin(along * 17.0)), 4.0);
	float edge = 0.0015 + chips * 0.003 + fibers * 0.0015 + notch * 0.012;
	return 1.0 - smoothstep(edge, edge + 0.0015, across);
}

void fragment() {
	float opacity = COLOR.a;
	float tear = edge_wear(UV.x, UV.y, 1.0);
	tear = max(tear, edge_wear(UV.x, 1.0 - UV.y, 4.0));
	tear = max(tear, edge_wear(UV.y, UV.x * 2.8, 2.0));
	tear = max(tear, edge_wear(UV.y, (1.0 - UV.x) * 2.8, 8.0));
	vec2 corner = min(UV, 1.0 - UV);
	float crease = 1.0 - smoothstep(0.022, 0.024, corner.x * 2.3 + corner.y);
	float worn_edge = 1.0 - smoothstep(0.007, 0.065, min(corner.x * 2.8, corner.y));
	float dust = step(0.994, grain(floor(FRAGCOORD.xy)));
	float scratch_center = 0.715 + 0.016 * UV.y;
	float scratch = (1.0 - smoothstep(0.0004, 0.0011, abs(UV.x - scratch_center)))
		* smoothstep(0.13, 0.22, UV.y) * (1.0 - smoothstep(0.72, 0.86, UV.y));
	float wear = 0.055 + worn_edge * 0.25 + dust * 0.28 + scratch * 0.20;
	vec3 faded_ink = vec3(0.96, 0.91, 0.85);
	vec3 paper = vec3(0.991, 0.986, 0.975);
	float mask = max(tear, crease);
	COLOR = vec4(mix(faded_ink, paper, mask), max(wear, mask) * opacity);
}
