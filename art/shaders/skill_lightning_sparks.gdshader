shader_type spatial;
// Short bright streaks that dart out along the ground from the point a bolt lands, drawn from a
// formula on a flat square. UV 0.5, 0.5 is the point. The streaks do not go off together: they come
// in waves of one or two, a wave every wave_gap of progress, and each races out to the edge within
// streak_span of progress, then is gone. progress goes 0 to 1 over the whole play.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.72, 1.0, 1.0);
uniform float streak_count = 16.0;
// Progress between two waves, and the progress one streak lives. Waves come about 0.65 per streak.
uniform float wave_gap = 0.07;
uniform float streak_span = 0.18;
// Thickness of a streak across, in the square's half size.
uniform float thickness = 0.018;
// Length of a streak, in the square's half size.
uniform float streak_length = 0.45;
// How far a streak bends off a straight line.
uniform float wobble = 0.05;
uniform float seed_value = 0.0;
uniform float progress = 0.0;
uniform float fade = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1 + seed_value * 311.7) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x) + 3.14159265;
	float sector = floor(ang / 6.2831853 * streak_count);
	float centre_ang = (sector + 0.2 + 0.6 * hash(sector)) / streak_count * 6.2831853;
	// Wander of this streak along its length.
	float bend = sin(r * 40.0 + hash(sector + 9.0) * 6.28) * wobble;
	float off = (ang - centre_ang) * r + bend * r;
	// Spread the streaks round the circle so the ones of one wave are not neighbours.
	float slot = mod(sector * 5.0, streak_count);
	float start = floor(slot * 0.65) * wave_gap;
	float local = (progress - start) / streak_span;
	float alive = step(0.0, local) * step(local, 1.0);
	float head = clamp(local, 0.0, 1.0) * (0.6 + 0.4 * hash(sector + 3.0));
	float tail = head - streak_length * (0.6 + 0.4 * hash(sector + 5.0));
	float inside = step(tail, r) * step(r, head);
	float along = clamp((r - tail) / max(head - tail, 0.001), 0.0, 1.0);
	float core = smoothstep(thickness, 0.0, abs(off));
	float glow = smoothstep(thickness * 4.0, 0.0, abs(off)) * 0.4;
	float a = (core + glow) * inside * along * alive * (1.0 - local * 0.5) * fade * step(r, 1.0);
	ALBEDO = mix(glow_color.rgb, core_color.rgb, core) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
