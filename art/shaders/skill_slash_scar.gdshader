shader_type spatial;
// Cut a falling blade leaves in the floor, on one flat plane laid along the cut (local X): a
// straight dark line, widest at its middle and narrowing to a point at both ends, with a softer
// darker band round it. It opens from the middle out over open_time, stays, then fades over the
// last fade_time of hold_time. SkillAreaFx sets age, half_length and the colours (shades of the
// floor under the hit).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Colours come from the floor under the hit at run time; these defaults are only for the editor.
uniform vec4 core_color : source_color = vec4(0.06, 0.05, 0.04, 1.0);
uniform vec4 halo_color : source_color = vec4(0.2, 0.18, 0.15, 1.0);
// Half the length of the cut and its half width at the middle, in metres; how wide the halo
// reaches past the cut, and how much the edge wavers.
uniform float half_length = 2.5;
uniform float belly = 0.12;
uniform float halo_width = 0.15;
uniform float halo_alpha = 0.5;
uniform float jag = 0.25;
uniform float age = 0.0;
uniform float open_time = 0.06;
uniform float hold_time = 2.0;
uniform float fade_time = 0.6;
uniform float seed = 0.0;

varying vec2 local_xz;

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	float a = fract(sin(i * 127.1 + seed * 17.3) * 43758.5453);
	float b = fract(sin((i + 1.0) * 127.1 + seed * 17.3) * 43758.5453);
	return mix(a, b, f * f * (3.0 - 2.0 * f));
}

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float u = local_xz.x / max(half_length, 0.001);
	float open = half_length * (1.0 - pow(1.0 - clamp(age / max(open_time, 0.001), 0.0, 1.0), 3.0));
	float shown = 1.0 - smoothstep(open - 0.05, open, abs(local_xz.x));
	float life = 1.0 - smoothstep(hold_time - fade_time, hold_time, age);
	float shape = sqrt(max(1.0 - u * u, 0.0));
	float w = belly * shape * (1.0 + jag * (noise1(local_xz.x * 6.0) - 0.5));
	float d = abs(local_xz.y) - w;
	float core = 1.0 - smoothstep(-0.01, 0.01, d);
	float halo = (1.0 - smoothstep(0.0, halo_width * mix(0.4, 1.0, shape), d)) * step(0.0, d) * halo_alpha;
	float a_core = core * shown * life;
	float a_halo = halo * shape * shown * life;
	vec4 acc = vec4(halo_color.rgb * a_halo, a_halo);
	acc = vec4(core_color.rgb * a_core, a_core) + acc * (1.0 - a_core);
	ALBEDO = acc.rgb;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
