shader_type spatial;
// Steel struck on steel: a white-hot middle in a soft disc of light, a thin flare across it and tapered splinters of fire thrown out all
// round. One quad that faces the camera, over whatever stands in front. `progress` runs it out; it is full from the start, so it also
// reads in the frame a hit stop holds.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.82, 1.0);
uniform vec4 body_color : source_color = vec4(1.0, 0.72, 0.2, 1.0);
uniform vec4 deep_color : source_color = vec4(1.0, 0.26, 0.03, 1.0);
uniform float brightness = 1.6;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
// 1 normal, 0 when flashing is reduced.
uniform float flicker = 1.0;

const float RAYS = 23.0;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 47.0) * 47453.5453);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x + 0.00001) / TAU + 0.5;
	float left = 1.0 - progress;
	float gone = 1.0 - left * left;

	float splinters = 0.0;
	for (int i = 0; i < 4; i++) {
		float layer = float(i);
		float cell = turn * RAYS + layer * 0.37;
		// The last cell meets the first one round the back.
		float id = mod(floor(cell), RAYS) + layer * 40.0;
		float reach = mix(0.16, 0.92, hash(id));
		float at = reach * mix(0.5, 1.0, gone);
		float size = mix(0.06, 0.15, hash(id + 7.0)) * mix(1.2, 0.7, gone);
		float along = (r - at) / size;
		float across = (fract(cell) - 0.5 - (hash(id + 3.0) - 0.5) * 0.5) * TAU / RAYS * r;
		float width = 0.019 * mix(0.6, 1.2, hash(id + 11.0)) * max(1.0 - along * along, 0.0);
		float body = width > 0.0 ? clamp(1.0 - abs(across) / width, 0.0, 1.0) : 0.0;
		float lives = smoothstep(progress - 0.15, progress + 0.15, mix(0.3, 1.0, hash(id + 19.0)));
		splinters = max(splinters, body * lives);
	}
	float middle = exp(-r * r * 46.0) * 1.8 * left * left;
	float disc = (1.0 - smoothstep(0.34, 0.42, r)) * mix(0.10, 0.22, smoothstep(0.1, 0.4, r)) * left * left;
	float flare = exp(-abs(p.y) * 130.0) * exp(-abs(p.x) * 3.6) * left * left;
	float halo = exp(-r * r * 9.0) * 0.4 * left;

	vec3 fire = mix(deep_color.rgb, body_color.rgb, smoothstep(0.1, 0.75, splinters));
	fire = mix(fire, core_color.rgb, smoothstep(0.65, 1.0, splinters));
	vec3 color = fire * smoothstep(0.0, 0.3, splinters) * mix(1.0, 0.75, progress);
	color += core_color.rgb * (middle + flare) * mix(0.35, 1.0, flicker) + body_color.rgb * (disc + halo) * mix(0.5, 1.0, flicker);
	ALBEDO = clamp(color * brightness * smoothstep(1.0, 0.94, r), vec3(0.0), vec3(3.0));
}
