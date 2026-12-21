shader_type spatial;
// Where a Spirit Talisman lands: a flat square as wide as the area it damages, so the outer ring of
// the burst sits exactly on that area's edge. Instance custom data: x the share of its life gone, y the
// talisman's colour (0 red, 1 yellow, 2 blue, 3 white), z 1 for the last one of a cast, w a seed. The
// instance colour is the talisman's tint. First a ring of runes appears and draws in to the centre,
// then the blast runs out; the last one is followed by a second, slower shock ring.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
// 1 lets the core flash, 0 keeps it dim (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

float band(float r, float at, float width) {
	return exp(-pow((r - at) / width, 2.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float life = v_custom.x;
	int kind = int(v_custom.y + 0.5);
	float last = v_custom.z;
	float seed = v_custom.w;
	vec3 tint = COLOR.rgb;
	vec3 colour = vec3(0.0);

	// The rune ring: shows at once, then draws in to the centre.
	float draw_in = clamp(life / 0.28, 0.0, 1.0);
	if (life < 0.28) {
		float at = 0.55 * (1.0 - draw_in * draw_in);
		float runes = step(0.45, fract((a / TAU + seed) * 12.0)) * band(r, at * 0.78, 0.05);
		colour += mix(tint, core_color.rgb, 0.4) * (band(r, at, 0.03) + runes) * mix(1.0, 1.3, last);
	}

	// The blast: a ring running out to the edge over a faint fill.
	float t = clamp((life - 0.18) / 0.62, 0.0, 1.0);
	if (life > 0.18) {
		float run = 1.0 - pow(1.0 - t, 3.0);
		float fade = 1.0 - smoothstep(0.55, 1.0, t);
		float ring = band(r, run * 0.93, 0.04 + 0.04 * (1.0 - t));
		float fill = step(r, run * 0.93) * (1.0 - t) * 0.22;
		float core = exp(-r * r * 16.0) * pow(1.0 - t, 2.0) * 1.3 * mix(0.35, 1.0, flicker);
		float marks = 0.0;
		float reach = step(r, run * 0.95) * smoothstep(0.12, 0.35, r);
		if (kind == 0) {
			// Red: tongues of fire.
			float tongue = 0.5 + 0.5 * sin(a * 9.0 + seed * 20.0 + sin(r * 11.0));
			marks = pow(tongue, 4.0) * reach * (1.0 - t) * 1.2;
			fill *= 1.6;
		} else if (kind == 1) {
			// Yellow: rune lines running out.
			marks = pow(abs(cos(a * 4.0 + seed * TAU)), 60.0) * reach * (1.0 - t) * 1.4
					+ band(r, run * 0.6, 0.02) * step(0.5, fract(a / TAU * 16.0)) * (1.0 - t);
		} else if (kind == 2) {
			// Blue: cold streaks that bend as they go.
			marks = pow(abs(cos(a * 5.0 + r * 4.0 + seed * TAU)), 30.0) * reach * (1.0 - t);
		} else {
			// White: small flakes like silver paper.
			float cell = fract(sin(floor(a * 7.0) * 37.0 + floor((r - run * 0.4) * 9.0) * 91.0 + seed * 13.0) * 4375.0);
			marks = step(0.86, cell) * reach * (1.0 - t) * 1.3;
		}
		colour += (tint * (ring * 1.4 + fill + marks) + core_color.rgb * (core + ring * 0.35)) * fade;
	}

	// The last talisman's second shock ring, from the centre to the same edge.
	float s = clamp((life - 0.42) / 0.58, 0.0, 1.0);
	if (last > 0.5 && life > 0.42) {
		colour += mix(tint, core_color.rgb, 0.6) * band(r, (1.0 - pow(1.0 - s, 2.0)) * 0.93, 0.05) * (1.0 - s) * 1.3;
	}

	ALBEDO = clamp(colour * (1.0 - step(1.0, r)), vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
