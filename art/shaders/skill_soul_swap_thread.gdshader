shader_type spatial;
// The string and the burst line of Soul Swap, one flat quad lying along the line from the commander to the soul
// (UV.x runs along it, 0 at the commander, `length_m` metres to the soul; UV.y runs across it, the quad reaching
// `quad_half_m` metres to each side). What shows is the strip `half_m` metres either side of the line: a thin
// string while the soul waits, and the band of the burst, whose edge is exactly where it hits, when `half_m` is
// half the width of the line. `reveal` 0 to 1 is how far along the line the burst has run: it lights up behind the
// front and a short bright head rides at the front. `blink` 1 makes the string pulse slowly (it is the warning of
// a string that is nearly out of reach), `flicker` 0 (Reduce flashing) holds it at a steady dim light instead.
// `fade` dims everything, game_time comes from the effect so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 string_color : source_color = vec4(0.62, 0.78, 1.0, 1.0);
uniform vec4 band_color : source_color = vec4(0.58, 0.45, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float length_m = 10.0;
uniform float quad_half_m = 1.1;
uniform float half_m = 0.06;
// Share of the band that is the soft part of its edge, and the metres the bright head at the front is long.
uniform float edge_share = 0.25;
uniform float head_m = 0.8;
// Metres between two beads of light running along the string, and their speed.
uniform float bead_gap = 1.2;
uniform float bead_speed = 3.0;
// 0 while only the string shows, 1 when the band shows.
uniform float swell : hint_range(0.0, 1.0) = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float blink_rate = 1.2;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

void fragment() {
	float along = UV.x * length_m;
	float across = abs(UV.y * 2.0 - 1.0) * quad_half_m;
	float edge = max(half_m * edge_share, 0.01);
	float inside = 1.0 - smoothstep(half_m - edge, half_m, across);
	// The bright middle of the string or of the band.
	float middle = 1.0 - smoothstep(0.0, max(half_m * 0.35, 0.01), across);
	float bead = 0.5 + 0.5 * sin((along - game_time * bead_speed) / bead_gap * 6.2831853);
	float thread = inside * (0.55 + 0.45 * bead * flicker);
	float seen = clamp(1.0 - smoothstep(reveal - 0.0001, reveal + 0.0001, UV.x), 0.0, 1.0);
	float head = clamp(1.0 - (reveal * length_m - along) / head_m, 0.0, 1.0) * seen;
	float band = inside * (0.35 + 0.5 * head) * seen;
	float pulse = mix(1.0, mix(0.2, 1.0, 0.5 + 0.5 * sin(game_time * 6.2831853 * blink_rate)), blink * flicker);
	float steady = mix(1.0, 0.6, blink * (1.0 - flicker));
	float a = mix(thread, band, swell) * pulse * steady;
	float white = mix(middle * 0.6, middle * 0.5 + head * 0.7, swell) * mix(0.5, 1.0, flicker);
	vec3 col = mix(mix(string_color.rgb, band_color.rgb, swell), core_color.rgb, clamp(white, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * fade;
}
