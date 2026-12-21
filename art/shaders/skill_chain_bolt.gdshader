shader_type spatial;
// One jagged piece of the chain bolt, drawn as a MultiMesh instance of a unit quad. The instance's X axis is the
// piece itself (its length is the piece's length, so the quad runs from where it starts to where it ends) and the
// length of its Y axis is its width in metres; the quad turns round that axis to face the camera. The bolt is a
// broken line with sharp corners, with thin side branches. INSTANCE_CUSTOM.x is the seconds since the strike
// (negative hides the piece), y the gain, z a seed of the shape. The instance colour carries: r how strong the
// strike is (0 the first of a chain, 1 the last: thicker core, more branches), g the piece's opacity, b how far it
// has drawn back towards its start while it goes out.
// `flicker` 0 keeps the shape still and lowers the core, for Reduce flashing.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 light_color : source_color = vec4(0.55, 0.5, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.3, 0.1, 0.65, 1.0);
uniform vec4 core_color : source_color = vec4(0.86, 0.94, 1.0, 1.0);
// Half width of the white core and of the glow, in the piece's half width.
uniform float core_width = 0.09;
uniform float glow_width = 0.22;
// Sideways wander, in the piece's half width, and corners in its length.
uniform float jag = 0.5;
uniform float jag_freq = 9.0;
uniform float flicker = 1.0;
// Times a second the shape is redrawn while flicker is on.
uniform float flicker_rate = 22.0;
// Share of the core that stays when flicker is 0.
uniform float calm_core = 0.7;

varying vec4 v_custom;
varying vec4 v_color;
varying float v_aspect;

float hash(float n, float seed) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

// Straight between its points, so the bolt turns sharply.
float broken(float x, float seed) {
	float i = floor(x);
	return mix(hash(i, seed), hash(i + 1.0, seed), fract(x)) * 2.0 - 1.0;
}

// Sideways position at u along the piece: nothing at either end, so the bolt lands on the points.
float bolt_path(float u, float seed) {
	float taper = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.86, 1.0, u));
	return (broken(u * jag_freq, seed) * jag + broken(u * jag_freq * 2.6 + 5.0, seed) * jag * 0.3) * taper;
}

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	float width = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 side = normalize(cross(axis, to_cam) + vec3(0.0001, 0.0, 0.0));
	vec3 world = centre + axis * VERTEX.x + side * VERTEX.y * width;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;
	v_aspect = width * 0.5 / max(length(axis), 0.01);
}

void fragment() {
	float age = v_custom.x;
	float gain = v_custom.y;
	float level = v_color.r;
	float seed = v_custom.z + floor(max(age, 0.0) * flicker_rate) * flicker;
	float u = UV.x;
	float x = (UV.y - 0.5) * 2.0;
	float path = bolt_path(u, seed);
	float slope = (bolt_path(u + 0.004, seed) - path) / 0.004 * v_aspect;
	float d = abs(x - path) / sqrt(1.0 + slope * slope);
	float thick = core_width * mix(0.8, 1.6, level);
	float core = smoothstep(thick, thick * 0.3, d);
	float glow = exp(-d / (glow_width * mix(0.8, 1.2, level)));
	// Side branches: one on the first strike, up to four on the last.
	float branch = 0.0;
	int branches = 1 + int(level * 3.0 + 0.5);
	for (int i = 0; i < branches; i++) {
		float n = float(i);
		float from = 0.1 + 0.65 * hash(n + 3.0, seed);
		float along = u - from;
		float reach = 0.1 + 0.12 * hash(n + 11.0, seed);
		if (along > 0.0 && along < reach) {
			float way = hash(n + 17.0, seed) > 0.5 ? 1.0 : -1.0;
			float at = bolt_path(from, seed) + way * along / reach * 0.65 + broken(u * jag_freq * 4.0 + n, seed) * 0.08;
			float tip = 1.0 - along / reach;
			branch = max(branch, smoothstep(thick * 0.55, 0.0, abs(x - at)) * tip);
		}
	}
	float life = step(0.0, age) * v_color.g * step(u, 1.0 - v_color.b);
	vec3 body = mix(deep_color.rgb, light_color.rgb, smoothstep(0.0, 1.0, glow * glow));
	vec3 col = body * glow * 0.75 + light_color.rgb * branch * 1.2
			+ core_color.rgb * core * mix(calm_core, 1.0, flicker) * 1.2;
	// Nothing at the quad's own side edges.
	col *= 1.0 - smoothstep(0.85, 1.0, abs(x));
	ALBEDO = col * life * gain;
	ALPHA = 1.0;
}
