shader_type spatial;
// Small glowing sprites shared by skill effects, all drawn from one multimesh of quads. Each instance
// sets, in its custom data, x: how far through its life it is (0 to 1), y: a seed, z: what it is
// (0 expanding ring lying flat on the floor, 1 burst, 2 spark, 3 broken-off fragment, 4 rune glyph,
// 5 soft glow). Every kind but the ring faces the camera. The instance colour tints it. SkillSprites
// moves and sizes the instances; added to what is behind.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform float brightness = 1.0;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: no white-hot cores, dimmer sprites.
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 centre_world = MODEL_MATRIX[3].xyz;
	v_custom = INSTANCE_CUSTOM;
	if (INSTANCE_CUSTOM.z < 0.5) {
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(centre_world + vec3(VERTEX.x * scale.x, 0.0, -VERTEX.y * scale.y), 1.0);
	} else {
		vec4 centre = VIEW_MATRIX * vec4(centre_world, 1.0);
		POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * scale.xy, 0.0), 1.0);
	}
}

// 1 on the segment from a to b, fading to 0 within a short distance.
float stroke(vec2 q, vec2 a, vec2 b) {
	vec2 pa = q - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return 1.0 - smoothstep(0.035, 0.085, length(pa - ba * h));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float life = clamp(v_custom.x, 0.0, 1.0);
	float seed = v_custom.y;
	int kind = int(v_custom.z + 0.5);
	vec3 tint = COLOR.rgb;
	vec3 hot = mix(tint, vec3(1.0), 0.65);
	vec3 colour = vec3(0.0);

	if (kind == 0) {
		// Ring: runs out to the edge of the quad, thinning as it goes, with a soft trail behind it.
		float run = 0.95 * (1.0 - pow(1.0 - life, 3.0));
		float width = 0.025 + 0.05 * (1.0 - life);
		float ring = exp(-pow((r - run) / width, 2.0));
		float trail = smoothstep(run - 0.28, run, r) * (1.0 - step(run, r)) * 0.35;
		colour = (tint * (ring * 1.3 + trail) + hot * ring * 0.4 * mix(0.3, 1.0, flicker)) * pow(1.0 - life, 1.2);
	} else if (kind == 1) {
		// Burst: a hot core, a ring running out and a few thin spikes.
		float a = atan(p.y, p.x + 0.00001);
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
	} else if (kind == 3) {
		// Fragment: a turning diamond with a bright rim that cools as it fades.
		float angle = seed * TAU + life * 5.0 * sign(seed - 0.5);
		vec2 q = vec2(cos(angle) * p.x - sin(angle) * p.y, sin(angle) * p.x + cos(angle) * p.y);
		float d = abs(q.x) * 1.7 + abs(q.y) * 0.75;
		float body = 1.0 - smoothstep(0.55, 0.65, d);
		float rim = body * smoothstep(0.3, 0.6, d);
		colour = (tint * body * 0.55 + hot * rim * 1.3) * pow(1.0 - life, 1.2);
	} else if (kind == 4) {
		// Rune glyph: a faint round frame with three strokes picked by the seed, fading in and out.
		float frame = 1.0 - smoothstep(0.02, 0.06, abs(r - 0.8));
		float marks = 0.0;
		for (int i = 0; i < 3; i++) {
			float s = fract(seed * 13.7 + float(i) * 0.37);
			vec2 a = vec2(floor(s * 3.0) - 1.0, floor(fract(s * 7.1) * 3.0) - 1.0) * 0.42;
			vec2 b = vec2(floor(fract(s * 5.3) * 3.0) - 1.0, floor(fract(s * 11.3) * 3.0) - 1.0) * 0.42;
			marks = max(marks, stroke(p, a, b));
		}
		float k = sin(life * PI);
		colour = (tint * (frame * 0.3 + marks * 0.8)) * k;
	} else {
		// Glow: a soft round light.
		colour = tint * exp(-r * r * 4.0) * pow(1.0 - life, 1.5);
	}
	ALBEDO = clamp(colour * brightness * fade * mix(0.8, 1.0, flicker), vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
