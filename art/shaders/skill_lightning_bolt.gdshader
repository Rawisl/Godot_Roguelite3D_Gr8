shader_type spatial;
// A jagged lightning bolt drawn from a formula, on a tall quad that turns round the vertical axis
// to face the camera. UV.y runs from the sky (0) to the ground (1); the bolt reveals itself from
// the top down as reach goes 0 to 1 and lands exactly at the foot of the quad.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.72, 1.0, 1.0);
// Half width of the white core and of the glow, in the quad's half width.
uniform float core_width = 0.05;
uniform float glow_width = 0.3;
// Sideways wander of the bolt, in the quad's half width, and how fast it changes along the height.
uniform float jag = 0.4;
uniform float jag_freq = 9.0;
// Half width of the quad over its height: turns the sideways wander into a true slope, so a steep
// stretch is measured across the bolt and does not thin out and break.
uniform float aspect = 0.1;
uniform float seed_value = 0.0;
// 0 hides the bolt, 1 shows it all; the tip travels down as it grows.
uniform float reach = 1.0;
uniform float fade = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1 + seed_value * 311.7) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// Sideways position of the bolt at height v: nothing at the top and at the foot, so the bolt lands
// on the point.
float bolt_path(float v) {
	float taper = smoothstep(0.0, 0.1, v) * (1.0 - smoothstep(0.82, 1.0, v));
	float p = (noise1(v * jag_freq) * 2.0 - 1.0) * jag;
	p += (noise1(v * jag_freq * 2.7 + 5.0) * 2.0 - 1.0) * jag * 0.3;
	return p * taper;
}

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - centre;
	to_cam.y = 0.0;
	to_cam = normalize(to_cam + vec3(0.0001, 0.0, 0.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 world = centre + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float v = UV.y;
	float x = (UV.x - 0.5) * 2.0;
	// Wander grows from nothing at the top to full, then closes to the ground point at the foot.
	float path = bolt_path(v);
	float slope = (bolt_path(v + 0.004) - path) / 0.004 * aspect;
	float d = abs(x - path) / sqrt(1.0 + slope * slope);
	float core = smoothstep(core_width, 0.0, d);
	float glow = exp(-d / glow_width) * 0.55;
	float revealed = step(v, reach);
	float tip = smoothstep(reach, reach - 0.08, v);
	float along = smoothstep(0.0, 0.05, v);
	float a = (core + glow) * revealed * mix(1.0, tip, 0.6) * along * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, core) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
