shader_type spatial;
// The paper lantern of Soul Lantern: a lathe-turned body whose UV x runs round it and y runs from the bottom
// (0) to the top (1). Ribs run up the body between eight marks, one for each soul the lantern can hold; the
// first `souls` marks are lit. The paper glows from within: dim while the lantern waits (waiting_light),
// full at `brightness` 1 as it rises to the blast, with a short white `flare` over it when it is full.
// game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 paper_color : source_color = vec4(0.96, 0.88, 0.58, 1.0);
uniform vec4 glow_color : source_color = vec4(0.36, 0.95, 0.78, 1.0);
uniform vec4 rib_color : source_color = vec4(0.42, 0.3, 0.14, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Marks on the body; the lathe is built with this many sectors in mind.
uniform float mark_count = 8.0;
// 1 once the lantern is full: a band of light climbs it and it glows stronger.
uniform float full : hint_range(0.0, 1.0) = 0.0;
// 1 lit, lower as the time runs out.
uniform float power : hint_range(0.0, 1.0) = 1.0;
// Marks lit, 0 to mark_count (fractions fade the next one in).
uniform float souls = 0.0;
// Brightness of the lantern while it waits, against 1 at the blast.
uniform float waiting_light : hint_range(0.0, 1.0) = 0.5;
// 0 waiting, 1 about to blast.
uniform float brightness : hint_range(0.0, 1.0) = 0.0;
// White flash over the whole body, 0 to 1.
uniform float flare : hint_range(0.0, 1.0) = 0.0;
uniform float game_time = 0.0;
// 1 lets the light breathe, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

void fragment() {
	float u = UV.x * mark_count;
	float h = UV.y;
	float sector = floor(u);
	vec2 local = vec2(fract(u), h);
	// A rib on every sector border, thin bands round the top and the bottom.
	float rib = 1.0 - smoothstep(0.02, 0.06, min(local.x, 1.0 - local.x));
	float band = max(1.0 - smoothstep(0.03, 0.09, h), 1.0 - smoothstep(0.03, 0.09, 1.0 - h));
	float frame = max(rib, band);
	// The mark: a small lozenge at the middle of the sector.
	vec2 m = abs(local - vec2(0.5, 0.5)) * vec2(2.6, 4.2);
	float mark = 1.0 - smoothstep(0.55, 0.8, m.x + m.y);
	float lit = clamp(souls - sector, 0.0, 1.0);
	float breathe = 1.0 + 0.06 * sin(game_time * 3.0 + sector) * flicker;
	float light = mix(waiting_light, 1.0, brightness) * breathe;
	// Paper lit from within: warmer at the middle of the body, greenish towards the ends.
	float belly = 1.0 - abs(h - 0.5) * 1.6;
	vec3 paper = mix(glow_color.rgb, paper_color.rgb, clamp(belly, 0.0, 1.0));
	vec3 colour = paper * light;
	colour = mix(colour, rib_color.rgb * mix(0.4, 0.9, light), frame);
	vec3 mark_colour = mix(rib_color.rgb * 0.7, core_color.rgb * 1.3, lit);
	colour = mix(colour, mark_colour, mark * (1.0 - frame) * mix(0.55, 1.0, lit));
	colour = mix(colour, core_color.rgb, flare * (1.0 - frame * 0.6));
	float climb = exp(-pow((h - fract(game_time * 0.7)) / 0.08, 2.0)) * full * flicker;
	colour += glow_color.rgb * (climb * 0.9 + full * 0.18) * (1.0 - frame);
	ALBEDO = colour * mix(0.35, 1.0, power);
}
