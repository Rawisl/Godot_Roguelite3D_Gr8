shader_type spatial;
// The thin ring After Image lays on the ground, drawn as one MultiMesh of
// flat quads `half_m` metres from the centre to each edge (INSTANCE_CUSTOM.x is how far the wait for the burst has
// come, 0 to 1, or -1 when there is none; y is how far the wave of the burst has run, 0 to 1, or -1 when there is
// none). The waiting line is `line_m` wide and its outer edge is exactly `ring_m` metres out, the reach of the burst,
// and it grows brighter as the burst nears. The wave is a band that runs out from the middle and has its front on
// `ring_m` at the end. `fade` dims everything (the rim uses it to go out), game_time comes from the effect so it
// holds on Pause, `flicker` 0 (Reduce flashing) keeps the pulse still.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.25, 0.85, 0.82, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ring_m = 3.0;
uniform float half_m = 3.4;
uniform float line_m = 0.07;
uniform float wave_m = 0.45;
// How see-through the inside of the wave is.
uniform float inner_alpha : hint_range(0.0, 1.0) = 0.16;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float d = length((UV * 2.0 - 1.0) * half_m);
	float inside = ring_m - d;
	float line = smoothstep(-0.01, 0.0, inside) * (1.0 - smoothstep(line_m - 0.01, line_m, inside));
	float wait = v_custom.x;
	float pulse = 1.0 + 0.25 * sin(game_time * 14.0) * wait * flicker;
	float a = 0.0;
	float whiten = 0.0;
	if (wait >= 0.0) {
		a = line * mix(0.35, 1.0, wait) * pulse;
		whiten = wait * 0.6;
	}
	// The wave: a bright front with a faint inside, running to the reach (0 to 1), then breaking into short
	// lines on the edge (1 to 1.4).
	float wave = v_custom.y;
	if (wave >= 0.0) {
		float run = min(wave, 1.0);
		float front = ring_m * (1.0 - (1.0 - run) * (1.0 - run));
		float behind = front - d;
		float reached = smoothstep(-0.01, 0.0, behind);
		float band = reached * (1.0 - smoothstep(0.0, wave_m, behind));
		float edge = reached * (1.0 - smoothstep(line_m, line_m * 2.0, behind));
		float broken = clamp((wave - 1.0) / 0.4, 0.0, 1.0);
		if (broken > 0.0) {
			float around = atan(UV.y - 0.5, UV.x - 0.5 + 0.00001) / TAU * 36.0;
			float dash = step(fract(around), 1.0 - broken);
			a = max(a, edge * dash * (1.0 - broken));
		} else {
			a = max(a, max(edge, max(band * 0.55, reached * inner_alpha)));
		}
		whiten = max(whiten, max(edge, band * 0.6));
	}
	vec3 col = mix(ring_color.rgb, core_color.rgb, whiten * mix(0.5, 1.0, flicker));
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * fade;
}
