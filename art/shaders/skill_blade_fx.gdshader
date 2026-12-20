shader_type spatial;
// Small glowing sprites of the Blade Rain, all drawn from one multimesh of camera-facing quads. Each
// instance sets, in its custom data, x: how far through its life it is (0 to 1), y: a seed, z: what
// it is (0 summoning portal, lying flat, 1 launch burst, 2 spark, 3 broken-off fragment). The instance colour
// tints it. BladeRainFx moves and sizes the instances; added to what is behind.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform float brightness = 1.0;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: no white flash, dimmer sprites.
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 centre_world = MODEL_MATRIX[3].xyz;
	v_custom = INSTANCE_CUSTOM;
	if (INSTANCE_CUSTOM.z < 0.5) {
		// A portal lies flat, parallel to the ground.
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(centre_world + vec3(VERTEX.x * scale.x, 0.0, -VERTEX.y * scale.y), 1.0);
	} else {
		vec4 centre = VIEW_MATRIX * vec4(centre_world, 1.0);
		POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * scale.xy, 0.0), 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float life = clamp(v_custom.x, 0.0, 1.0);
	float seed = v_custom.y;
	int kind = int(v_custom.z + 0.5);
	vec3 tint = COLOR.rgb;
	vec3 hot = mix(tint, vec3(1.0), 0.65);
	vec3 colour = vec3(0.0);

	if (kind == 0) {
		// Portal: a ring that opens, with turning rune ticks, a soft disc and a short white flash.
		float open = 1.0 - pow(1.0 - clamp(life / 0.28, 0.0, 1.0), 3.0);
		float close = 1.0 - smoothstep(0.62, 1.0, life);
		float radius = 0.78 * open * mix(0.8, 1.0, close);
		float ring = exp(-pow((r - radius) / 0.045, 2.0));
		float halo = exp(-pow((r - radius) / 0.2, 2.0)) * 0.35;
		float disc = (1.0 - smoothstep(radius - 0.04, radius, r)) * 0.3 * open;
		float ticks = step(0.5, fract(a / TAU * 10.0 + seed + life * 1.6))
			* exp(-pow((r - radius * 0.72) / 0.035, 2.0)) * 0.8;
		float flash = exp(-r * r * 5.0) * (1.0 - smoothstep(0.0, 0.32, life)) * 2.2;
		colour = tint * (ring * 1.1 + halo + disc + ticks) * close + hot * flash * mix(0.35, 1.0, flicker);
	} else if (kind == 1) {
		// Launch burst: a white-hot core, a ring running out and a few thin spikes.
		float run = 0.15 + 0.85 * (1.0 - pow(1.0 - life, 2.0));
		float ring = exp(-pow((r - run) / 0.06, 2.0)) * (1.0 - life);
		float core = exp(-r * r * 14.0) * pow(1.0 - life, 2.0) * 1.6;
		float spikes = pow(max(abs(cos(a * 3.0 + seed * TAU)), 0.0001), 24.0) * exp(-r * 2.6) * (1.0 - life) * 1.2;
		colour = tint * (ring * 1.2 + spikes) + hot * core * mix(0.4, 1.0, flicker);
	} else if (kind == 2) {
		// Spark: a soft dot with a small cross glint.
		float dot_glow = exp(-r * r * 7.0);
		float glint = (exp(-abs(p.x) * 22.0) * exp(-abs(p.y) * 3.0) + exp(-abs(p.y) * 22.0) * exp(-abs(p.x) * 3.0)) * 0.7;
		float k = pow(1.0 - life, 1.4) * smoothstep(0.0, 0.08, life + 0.08);
		colour = mix(tint, hot, dot_glow) * (dot_glow + glint) * k;
	} else {
		// Fragment: a turning diamond with a bright rim that cools as it fades.
		float angle = seed * TAU + life * 5.0 * sign(seed - 0.5);
		vec2 q = vec2(cos(angle) * p.x - sin(angle) * p.y, sin(angle) * p.x + cos(angle) * p.y);
		float d = abs(q.x) * 1.7 + abs(q.y) * 0.75;
		float body = 1.0 - smoothstep(0.55, 0.65, d);
		float rim = body * smoothstep(0.3, 0.6, d);
		float k = pow(1.0 - life, 1.2);
		colour = (tint * body * 0.55 + hot * rim * 1.3) * k;
	}
	ALBEDO = clamp(colour * brightness * fade * mix(0.8, 1.0, flicker), vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
