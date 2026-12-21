shader_type spatial;
// The geometric marks of Star Chart, flat quads drawn from a multimesh. Instance custom data: x how strongly it
// shows, y a phase, z how far it has opened (0 to 1), w 0 for a star waiting on the ground (an eight pointed
// figure of two squares, a small square inside and spokes) and 1 for the mark under a stunned enemy (a hollow
// six pointed figure, so the enemy stays clear). It turns slowly; game_time comes from the effect, so it holds
// on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 star_color : source_color = vec4(0.42, 0.62, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform float game_time = 0.0;
// 1 lets the light breathe, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

vec2 turned(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

float line_at(float d, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(d));
}

float square(vec2 p, float half_side) {
	return line_at(max(abs(p.x), abs(p.y)) - half_side, 0.035);
}

float triangle(vec2 p, float size) {
	float d = max(abs(p.x) * 0.866 + p.y * 0.5, -p.y) - size * 0.5;
	return line_at(d, 0.04);
}

void fragment() {
	float show = v_custom.x;
	float phase = v_custom.y * 6.2831;
	float open = max(v_custom.z, 0.001);
	vec2 p = (UV * 2.0 - 1.0) / open;
	float r = length(p);
	float turn = game_time * 0.5 + phase;
	float shape = 0.0;
	float middle = 0.0;
	if (v_custom.w < 0.5) {
		vec2 a = turned(p, turn);
		vec2 b = turned(p, turn + 0.7854);
		shape = max(square(a, 0.6), square(b, 0.6));
		shape = max(shape, square(turned(p, -turn * 1.7), 0.24) * 0.9);
		float spoke = max(line_at(a.x, 0.025), line_at(a.y, 0.025)) * step(0.3, r) * step(r, 0.82);
		float ring = line_at(r - 0.93, 0.03) * step(0.35, fract(atan(p.y, p.x + 0.00001) / 6.2831 * 8.0 - game_time * 0.2));
		shape = max(shape, max(spoke, ring));
		middle = exp(-r * r * 40.0);
	} else {
		vec2 a = turned(p, turn * 2.0);
		shape = max(triangle(a, 0.85), triangle(-a, 0.85));
		shape = max(shape, line_at(r - 0.92, 0.03) * 0.7);
	}
	float breathe = 1.0 + 0.15 * sin(game_time * 3.0 + phase) * flicker;
	vec3 col = star_color.rgb * shape + core_color.rgb * (middle + shape * 0.25);
	ALBEDO = col * show * breathe * (1.0 - step(1.0, r));
	ALPHA = 1.0;
}
