shader_type spatial;
// A stroke of the Brood Queen's fire (BroodRibbon): a hot line drawn along it, and behind that wisps that trail off, are
// torn thinner and turn to smoke; the line goes last. UV.x along, UV.y from the hot line 0 to the end of the tail 1,
// COLOR.r straight across from one edge to the other.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

// Width of the hot line, how torn it is from the first, how bright.
uniform float core_width : hint_range(0.0, 1.0) = 0.1;
uniform float torn : hint_range(0.0, 1.0) = 0.25;
uniform float brightness : hint_range(0.0, 2.0) = 1.0;
// Set by the script: metres it is long, how far it has run, how far it has burnt away, 0 hot to 1 cooled, seconds.
uniform float metres = 8.0;
uniform float share = 1.0;
uniform float apart = 0.0;
uniform float cooled = 0.0;
uniform float clock = 0.0;

void fragment() {
	float along = UV.x * metres;
	// The wisps slip back along it as it burns, the outer ones faster.
	float slip = clock * (0.5 + UV.y * 1.3);
	float clouds = texture(noise_texture, vec2(COLOR.r * 0.7 + 0.3, (along + slip) * 0.11)).r;
	float wisps = texture(noise_texture, vec2(COLOR.r * 0.85 + clouds * 0.1, (along + slip * 1.8) * 0.09)).b;
	float noise = wisps * 0.68 + clouds * 0.32;
	float ends = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 4.0);
	float line = exp(-UV.y * UV.y / (core_width * core_width * (1.0 - 0.6 * cooled)));
	float body = max((1.0 - UV.y) * 1.08, line);
	float gone = noise * (torn * 1.5 + 0.95 * cooled) * smoothstep(0.02, 0.5, UV.y) + apart * (0.5 + 0.65 * UV.y);
	float left = torn_by(gone, body, 0.38) * smoothstep(0.0, 0.25, ends);
	// The front is a point of white that throws light ahead.
	float ahead = (share - UV.x) * metres;
	left *= smoothstep(-0.05, 0.35 + noise * 0.8, ahead + 0.2 * step(0.999, share));
	float head = exp(-max(ahead, 0.0) * 0.9) * (1.0 - step(0.999, share));
	float heat = line * (1.05 - 0.45 * cooled) + (1.0 - UV.y) * 0.44 + (0.5 - noise) * 0.55 - cooled * 0.38 + head * 0.5;
	vec4 fire = burn(heat, left * brightness);
	ALBEDO = fire.rgb;
	ALPHA = fire.a;
}
