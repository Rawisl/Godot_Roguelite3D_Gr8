shader_type spatial;
// The magic barrier round the middle of the dark point map: a low curtain of light, bright along the
// ground and gone at the top, with slow streaks climbing it. Drawn on the side of a cylinder.
// While it keeps the commander out it is red (RingGate): the red runs round the ring both ways from
// where the commander went out, a tall hot crest at each front, and the blue comes back the same way.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 wall_color : source_color = vec4(0.35, 0.62, 1.0, 0.5);
uniform vec4 line_color : source_color = vec4(0.75, 0.9, 1.0, 0.95);
uniform float streaks = 48.0;
uniform float climb_speed = 0.15;

group_uniforms shut;
uniform vec4 shut_wall_color : source_color = vec4(1.0, 0.1, 0.06, 0.8);
uniform vec4 shut_line_color : source_color = vec4(1.0, 0.24, 0.12, 1.0);
// Share of the curtain's height the bright line on the ground takes while shut, 0.05 otherwise.
uniform float shut_line_height = 0.13;
// The crest of the red as it spreads, and of the blue as it comes back.
uniform vec4 shut_crest_color : source_color = vec4(1.0, 0.72, 0.4, 1.0);
uniform vec4 open_crest_color : source_color = vec4(0.8, 0.95, 1.0, 1.0);
// Share of the half ring a crest covers, and how far its edge flickers.
uniform float crest_width = 0.09;
uniform float crest_flicker = 0.025;
// How much of its light the red loses and gains as it breathes, and breaths a second.
uniform float shut_pulse = 0.25;
uniform float shut_pulse_speed = 1.2;

group_uniforms;
// Set by RingGate. Where the change starts, as a direction on the ground, and how far round the ring
// the red and then the blue have come: 0 not begun, 1 the whole ring.
uniform vec2 change_from = vec2(1.0, 0.0);
uniform float shut_spread : hint_range(0.0, 1.0) = 0.0;
uniform float open_spread : hint_range(0.0, 1.0) = 0.0;

varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

// 1 where a front has passed, x; its crest, y.
vec2 front(float along, float spread) {
	// From just before the start to past the far side, so that both ends are clean.
	float at = mix(-crest_width, 1.0 + crest_width, spread);
	float behind = at - along;
	float crest = smoothstep(-0.25 * crest_width, 0.0, behind) * smoothstep(crest_width, 0.0, behind);
	return vec2(smoothstep(-0.02, 0.02, behind), crest);
}

void fragment() {
	// The side of a CylinderMesh takes the upper half of its UV: 0 at the top, 0.5 at the ground.
	float up = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float streak = 0.5 + 0.5 * sin(UV.x * TAU * streaks + sin((up - TIME * climb_speed) * TAU) * 1.5);

	// 0 where the change starts, 1 on the far side of the ring.
	float along = acos(clamp(dot(normalize(ground), change_from), -1.0, 1.0)) / PI;
	along += crest_flicker * (sin(up * 11.0 - TIME * 17.0) * 0.6 + sin(up * 23.0 + TIME * 29.0) * 0.4);
	vec2 shut = front(along, shut_spread);
	vec2 open = front(along, open_spread);
	float red = shut.x * (1.0 - open.x);
	float pulse = 1.0 - shut_pulse * red * (0.5 + 0.5 * sin(TIME * shut_pulse_speed * TAU));

	vec4 wall = mix(wall_color, shut_wall_color, red);
	vec4 foot = mix(line_color, shut_line_color, red);
	float curtain = pow(1.0 - up, 2.0) * mix(0.45, 1.0, streak);
	float line = smoothstep(mix(0.05, shut_line_height, red), 0.0, up);
	vec3 color = mix(wall.rgb, foot.rgb, line);
	float light = max(curtain * wall.a * pulse, line * foot.a);

	// A crest stands far taller than the curtain.
	float tall = (1.0 - up * up) * mix(0.6, 1.0, streak);
	float shut_crest = shut.y * tall * shut_crest_color.a;
	float open_crest = open.y * tall * open_crest_color.a;
	color = mix(color, shut_crest_color.rgb, shut_crest);
	color = mix(color, open_crest_color.rgb, open_crest);
	ALBEDO = color;
	ALPHA = max(light, max(shut_crest, open_crest));
}
