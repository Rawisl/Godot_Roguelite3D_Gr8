shader_type spatial;
// Round an orb of blood (BloodOrb). tail 0: a bright heart in a thin whirl, facing the camera. tail 1: the blood it
// leaves behind, on a flat quad whose +Z end is the orb.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.8, 1.0);
uniform vec4 glow_color : source_color = vec4(0.9, 0.08, 0.2, 1.0);
uniform vec4 ink_color : source_color = vec4(0.25, 0.01, 0.06, 1.0);
uniform float tail = 0.0;
uniform float arms = 3.0;
// Set per mesh: how far it has turned (below 0 the other way round), and how far the tail is drawn out.
uniform float turn = 0.0;
uniform float shown = 1.0;

void vertex() {
	if (tail < 0.5) {
		// Before the ball of the orb, not inside it.
		vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
		float size = length(MODEL_MATRIX[0].xyz);
		middle.xyz -= normalize(middle.xyz) * 0.5 * size;
		POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy * size, 0.0), 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
}

void fragment() {
	if (tail < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float way = turn < 0.0 ? -1.0 : 1.0;
		float arm = fract((atan(p.y, p.x) * way / TAU + 0.5) * arms - abs(turn) * arms + r * 1.2);
		float line = 1.0 - smoothstep(0.03, 0.1, abs(r - 0.7 - 0.16 * (arm - 0.5)));
		float whirl = line * smoothstep(0.05, 0.9, arm);
		float heart = 1.0 - smoothstep(0.05, 0.3, r);
		ALBEDO = mix(mix(ink_color.rgb, glow_color.rgb, smoothstep(0.1, 0.5, arm)), core_color.rgb, max(heart, smoothstep(0.8, 1.0, arm)));
		ALPHA = max(whirl, heart * 0.9) * shown;
	} else {
		// 0 at the orb to 1 at the end of the tail.
		float back = 1.0 - UV.y;
		float wave = 0.08 * sin(back * 14.0 + turn * 20.0) * back;
		float off = abs(UV.x - 0.5 + wave) * 2.0;
		float width = mix(0.75, 0.08, back);
		float body = 1.0 - smoothstep(width * 0.6, width, off);
		float torn = mix(1.0, smoothstep(0.25, 0.55, fract(back * 4.0 + turn * 3.0)), smoothstep(0.35, 0.8, back));
		ALBEDO = mix(ink_color.rgb, glow_color.rgb, 1.0 - back * 0.7);
		ALPHA = body * torn * (1.0 - smoothstep(0.6, 1.0, back)) * shown;
	}
}
