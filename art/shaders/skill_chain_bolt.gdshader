shader_type spatial;
// One jagged leg of the chain bolt, drawn as a MultiMesh instance of a unit quad. The instance's X axis is the leg
// itself (its length is the leg's length, so the quad runs from where the leg starts to where it ends) and the
// length of its Y axis is the leg's width in metres; the quad turns round the leg to face the camera. The wander of
// the bolt is the one of skill_lightning_bolt.gdshader laid along the leg. INSTANCE_CUSTOM.x is the seconds since
// the strike (negative before it hides the leg), y the gain (later legs are brighter), z a seed of the shape.
// The leg shows at once and fades out over fade_life seconds, so the eye reads the order of the strikes.
// `flicker` 0 keeps the shape still and lowers the core, for Reduce flashing.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 light_color : source_color = vec4(0.55, 0.5, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.3, 0.1, 0.65, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Half width of the white core and of the glow, in the leg's half width.
uniform float core_width = 0.09;
uniform float glow_width = 0.3;
// Sideways wander, in the leg's half width, and how fast it changes along the leg.
uniform float jag = 0.55;
uniform float jag_freq = 14.0;
uniform float fade_life = 0.25;
uniform float flicker = 1.0;
// Times a second the shape of a leg is redrawn while flicker is on.
uniform float flicker_rate = 30.0;
// Share of the core that stays when flicker is 0.
uniform float calm_core = 0.7;

varying vec4 v_custom;
varying float v_aspect;

float hash(float n, float seed) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

float noise1(float x, float seed) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i, seed), hash(i + 1.0, seed), f * f * (3.0 - 2.0 * f));
}

// Sideways position of the bolt at u along the leg: nothing at either end, so the bolt lands on the points.
float bolt_path(float u, float seed) {
	float taper = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.82, 1.0, u));
	float p = (noise1(u * jag_freq, seed) * 2.0 - 1.0) * jag;
	p += (noise1(u * jag_freq * 2.7 + 5.0, seed) * 2.0 - 1.0) * jag * 0.3;
	return p * taper;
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
	v_aspect = width * 0.5 / max(length(axis), 0.01);
}

void fragment() {
	float age = v_custom.x;
	float gain = v_custom.y;
	float seed = v_custom.z + floor(max(age, 0.0) * flicker_rate) * flicker;
	float u = UV.x;
	float x = (UV.y - 0.5) * 2.0;
	float path = bolt_path(u, seed);
	float slope = (bolt_path(u + 0.004, seed) - path) / 0.004 * v_aspect;
	float d = abs(x - path) / sqrt(1.0 + slope * slope);
	float core = smoothstep(core_width, 0.0, d);
	float glow = exp(-d / glow_width);
	float life = pow(clamp(1.0 - age / fade_life, 0.0, 1.0), 1.5) * step(0.0, age);
	vec3 body = mix(deep_color.rgb, light_color.rgb, smoothstep(0.0, 1.0, glow * glow));
	vec3 col = body * glow * 0.8 + core_color.rgb * core * mix(calm_core, 1.0, flicker);
	ALBEDO = col * life * gain;
	ALPHA = 1.0;
}
