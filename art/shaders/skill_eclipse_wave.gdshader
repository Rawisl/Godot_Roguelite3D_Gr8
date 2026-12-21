shader_type spatial;
// The shockwave of Eclipse: a flat square as wide as the radius, where the ring stopped. `run` is how far the
// front has gone (0 to 1, the same curve the ring hits on, so the light reaches an enemy as it is hurt), `after`
// how much of the dying time is over (0 to 1). The main wave is not one circle: thick arcs of different lengths
// and weights with gaps between them, a little ahead of or behind one another, white gold at the front and orange
// behind, over only a hair line that marks the true front. Two thin rings follow, one fast and one slow, off
// centre and unevenly bright. At the radius the arcs break up and die. Light only, nothing is hurt by what is
// left.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 ring_color : source_color = vec4(1.0, 0.71, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.36, 0.05, 1.0);
uniform float run = 0.0;
uniform float after = 0.0;
uniform float game_time = 0.0;
// 1 keeps the middle's flash, 0 lowers it (Reduce flashing).
uniform float flicker = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float band(float r, float at, float width) {
	return exp(-pow((r - at) / width, 2.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = fract(atan(p.y, p.x + 0.00001) / TAU);
	// Eleven arcs of uneven length: the slots are bent so no two are as wide.
	float warped = fract(turn + 0.045 * sin(turn * TAU * 3.0 + 1.3) + 0.028 * sin(turn * TAU * 5.0));
	float slot = floor(warped * 11.0);
	float along = fract(warped * 11.0);
	float from = 0.04 + 0.22 * hash(slot);
	float to = 0.66 + 0.32 * hash(slot + 4.0);
	// Once it breaks each arc eats itself from both ends.
	float eat = after * (0.35 + 0.35 * hash(slot + 9.0));
	float arc = smoothstep(from + eat, from + eat + 0.12, along) * (1.0 - smoothstep(to - eat - 0.12, to - eat, along));
	float front = run * (0.965 + 0.035 * hash(slot + 2.0));
	float weight = 0.035 + 0.09 * hash(slot + 6.0);
	float behind = front - r;
	float edge = band(r, front - 0.012, 0.012) * 1.9;
	float body = step(0.0, behind) * (1.0 - smoothstep(weight * 0.3, weight, behind));
	float alive = 1.0 - smoothstep(0.35 + 0.5 * hash(slot + 12.0), 1.0, after);
	vec3 col = (core_color.rgb * edge + mix(flame_color.rgb, ring_color.rgb, clamp(1.0 - behind / weight, 0.0, 1.0)) * body * 1.1)
			* arc * alive;
	col += ring_color.rgb * band(r, run * 0.985, 0.005) * 0.45 * (1.0 - smoothstep(0.0, 0.25, after));
	// The two rings behind, off centre.
	vec2 q1 = p - vec2(0.035, -0.02);
	vec2 q2 = p + vec2(0.05, 0.03);
	float fast = run * 0.74;
	float slow = run * run * 0.5;
	float a1 = fract(atan(q1.y, q1.x + 0.00001) / TAU + game_time * 0.6);
	float a2 = fract(atan(q2.y, q2.x + 0.00001) / TAU - game_time * 0.35);
	col += ring_color.rgb * band(length(q1), fast, 0.01) * (0.25 + 0.75 * pow(a1, 2.0)) * 0.8 * (1.0 - smoothstep(0.0, 0.6, after));
	col += flame_color.rgb * band(length(q2), slow, 0.016) * (0.15 + 0.85 * pow(a2, 3.0)) * 0.55 * (1.0 - smoothstep(0.2, 0.9, after));
	// The ground under the middle lit for a moment.
	col += core_color.rgb * exp(-r * r * 30.0) * (1.0 - run) * mix(0.3, 1.0, flicker) * 2.0;
	col += flame_color.rgb * step(r, front) * (1.0 - smoothstep(0.0, 0.8, r)) * 0.14 * (1.0 - after);
	ALBEDO = clamp(col * step(r, 1.0), vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
