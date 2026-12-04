shader_type spatial;
// Build ring on a slot. Rounded square outline with a soft edge and a faint fill.
// Hovered, selected and focused rings get a thicker steady line and a glow around it.
// Depth test stays on so walls, towers and units hide it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(1.0, 1.0, 1.0, 0.6);
// Placeholder until Art picks a colour; palette `ruined` is too dark to read on the floor.
uniform vec4 ruined_color : source_color = vec4(0.78, 0.45, 0.23, 0.7);
// Golden brown: the slot picked for building.
uniform vec4 selected_color : source_color = vec4(0.92, 0.66, 0.28, 1.0);
// White: a slot within the commander's reach in Frontline. The one the wheel would
// open (focused) uses selected_color instead.
uniform vec4 near_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
// A ground cell that cannot take a new building because the ground limit is reached. Dim and
// with a dashed border, so it reads as locked without the colour.
uniform vec4 locked_color : source_color = vec4(0.55, 0.55, 0.58, 0.45);
// Dashes along each side of a locked ring.
uniform float locked_dashes = 5.0;
// Sizes are in metres, so resizing the plane only changes how much room the glow has.
uniform float box_half = 0.95;
uniform float border_width = 0.14;
uniform float corner_radius = 0.3;
uniform float edge_softness = 0.06;
uniform float fill_alpha = 0.12;
uniform float glow_falloff = 0.08;
uniform float glow_strength = 0.6;
uniform float pulse_speed = 2.5;
uniform float pulse_amount = 0.3;

// Set per slot from slot.gd.
uniform float ruined = 0.0;
uniform float hovered = 0.0;
uniform float selected = 0.0;
uniform float locked = 0.0;
uniform float near = 0.0;
uniform float focused = 0.0;

varying vec2 local_xz;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float d = rounded_box(local_xz, vec2(box_half), corner_radius);
	float lit = max(hovered, max(selected, focused));
	float bw = border_width * (1.0 + 0.5 * lit);
	// Distance to the border band, 0 inside it.
	float band = abs(d + bw * 0.5) - bw * 0.5;
	float border = 1.0 - smoothstep(0.0, edge_softness, band);
	float glow = exp(-max(band, 0.0) / glow_falloff) * glow_strength * lit;
	float inside = 1.0 - smoothstep(-edge_softness, 0.0, d);
	float pulse = 1.0 - pulse_amount * (0.5 + 0.5 * sin(TIME * pulse_speed));
	vec4 base = mix(mix(ring_color, locked_color, locked), ruined_color, ruined);
	// Hover stays white on a near slot.
	base = mix(base, near_color, near * (1.0 - hovered));
	vec4 c = mix(base, selected_color, max(selected, focused));
	// Locked: dashed border, steady (no pulse).
	vec2 a = abs(local_xz) / box_half;
	float along = a.x > a.y ? local_xz.y : local_xz.x;
	float dash = step(0.5, fract(along / (2.0 * box_half) * locked_dashes + 0.25));
	border *= mix(1.0, dash, locked);
	pulse = mix(pulse, 1.0, locked);
	float line = border * mix(pulse * base.a, 1.0, lit);
	ALBEDO = c.rgb;
	ALPHA = clamp(max(max(line, glow), inside * fill_alpha * (1.0 + lit)), 0.0, 1.0);
}
