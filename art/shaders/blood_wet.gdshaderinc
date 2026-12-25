// What every blood shader shares: the surface of thick liquid and the light on it. flow_map comes from
// tools/vfx/make_blood_textures.py: RG its slope, B its height, A the strings and clots in it.

uniform sampler2D flow_map : filter_linear_mipmap, repeat_enable;
// How uneven the surface is, and how sharp and strong the light on it.
uniform float rough_flow : hint_range(0.0, 3.0) = 1.0;
uniform float gloss : hint_range(0.0, 2.0) = 0.8;

// Two layers that slide over each other, so that nothing repeats and nothing stands still.
vec4 flowing(vec2 spot, vec2 drift) {
	vec4 a = texture(flow_map, spot + drift);
	vec4 b = texture(flow_map, spot.yx * 1.73 - drift * 0.6 + 0.37);
	return vec4((a.rg + b.gr) - 1.0, a.b * 0.6 + b.b * 0.4, max(a.a, b.a * 0.7));
}

// n and view are in the space of the camera, sky is up there. dark is the colour in the folds.
vec3 wet(vec3 body, vec3 dark, vec3 shine, vec3 n, vec3 view, vec3 sky) {
	float light = dot(n, sky) * 0.5 + 0.5;
	vec3 color = mix(dark, body, smoothstep(0.2, 0.95, light));
	float turned = 1.0 - clamp(dot(n, view), 0.0, 1.0);
	// Thick at the edge it is nearly black.
	color = mix(color, dark, turned * turned * 0.55);
	float mirror = max(dot(n, normalize(sky + view)), 0.0);
	return color + (shine * pow(mirror, 60.0) + body * pow(mirror, 9.0) * 0.4) * gloss;
}

// The round of a ribbon from where it is across it (-1 to 1) and how that changes over the screen.
vec3 tube(float across, vec2 change) {
	vec2 side = length(change) > 0.00001 ? normalize(change) : vec2(1.0, 0.0);
	float s = clamp(across, -1.0, 1.0);
	return vec3(side * s, sqrt(max(1.0 - s * s, 0.02)));
}
