shader_type spatial;
// A wave of Moon Beat on the ground: a flat square as wide as the wave's area, so both layers end exactly on its
// radius. Instance custom data: x the share of its life gone, y 1 for a wave on the beat (two layers) and 0 for
// a miss (one dim layer). A thin silver ring runs out fast; behind it a thicker violet layer with a soft trail.
// The middle stays clear so the commander and the enemies show.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 silver_color : source_color = vec4(0.88, 0.9, 1.0, 1.0);
uniform vec4 violet_color : source_color = vec4(0.62, 0.48, 1.0, 1.0);
// Brightness of the one layer of a miss.
uniform float miss_strength : hint_range(0.0, 1.0) = 0.4;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float k = v_custom.x;
	float on_beat = v_custom.y;
	float fade = 1.0 - smoothstep(0.6, 1.0, k);
	// The silver front, at the edge well before the end.
	float first = 1.0 - pow(1.0 - min(k / 0.65, 1.0), 3.0);
	float front = first * 0.985;
	float sharp = exp(-pow((r - front) / mix(0.01, 0.014, on_beat), 2.0));
	vec3 colour = silver_color.rgb * sharp * mix(miss_strength, 1.5, on_beat);
	// The violet layer behind it, thicker, trailing back towards the middle.
	float second = 1.0 - pow(1.0 - min(k / 0.85, 1.0), 2.5);
	float back = second * 0.95;
	float body = exp(-pow((r - back) / 0.055, 2.0));
	float trail = smoothstep(back - 0.3, back, r) * step(r, back) * 0.35;
	colour += violet_color.rgb * (body * 0.9 + trail) * on_beat;
	ALBEDO = colour * fade * (1.0 - step(1.0, r));
	ALPHA = 1.0;
}
