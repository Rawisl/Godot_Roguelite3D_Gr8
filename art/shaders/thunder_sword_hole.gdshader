shader_type spatial;
// Where a dragon of the lightning greatsword's last blow went into the ground (thunder_hole.gd), a flat quad with UV in metres from
// its middle: a black hole with broken edges, and jagged cracks that run out of it, fork and thin out. Lightning glows in
// them at first; then they are black, and go.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

// Seconds since it went in, until the glow is out, and until all of it is gone.
uniform float age = 0.0;
uniform float glow_time = 1.1;
uniform float life = 3.4;
// Seconds the cracks take to run out.
uniform float open_time = 0.14;
uniform float seed = 0.0;
// Metres the hole and the longest crack reach.
uniform float hole_size = 1.0;
uniform float crack_size = 3.5;
uniform vec4 scorch_color : source_color = vec4(0.035, 0.025, 0.06, 1.0);
// The broken edge that catches the light.
uniform vec4 lip_color : source_color = vec4(0.42, 0.38, 0.52, 1.0);

// The earth inside the hole.
uniform vec4 wall_color : source_color = vec4(0.20, 0.13, 0.17, 1.0);

const int CRACKS = 7;

varying vec2 p;

void vertex() {
	p = UV;
}

// A number of its own for each whole n, 0..1. It hardly grows what n is off by, or a crack would tear where two pieces meet.
float dice(float n) {
	float q = fract(floor(n + 0.5) * 0.6180339 + seed);
	return fract(q * (q + 17.17) * 3.7);
}

// Metres a crack strays to a side at a place along it: straight pieces with sharp bends between them.
float bends(float along, float own) {
	float n = along * 1.9 + own;
	float a = floor(n);
	return (mix(dice(a + own * 13.0), dice(a + 1.0 + own * 13.0), n - a) - 0.5) * 0.42 * smoothstep(0.3, 1.0, along);
}

// How far a place is inside a crack, 0 beside it to 1 in its middle.
float crack_at(vec2 at, float reach) {
	float found = 0.0;
	for (int i = 0; i < CRACKS; i++) {
		float own = float(i) + 1.0;
		float turn = (own + dice(own) * 0.7) / float(CRACKS) * 6.2831853;
		vec2 way = vec2(cos(turn), sin(turn));
		float long = reach * mix(0.55, 1.0, dice(own + 20.0));
		float along = dot(at, way);
		if (along < 0.0 || along > long) {
			continue;
		}
		float beside = at.x * way.y - at.y * way.x;
		float wide = 0.17 * (1.0 - along / long);
		found = max(found, 1.0 - smoothstep(wide * 0.5, wide, abs(beside - bends(along, own))));
		// It forks.
		float fork = long * mix(0.35, 0.5, dice(own + 40.0));
		float off = along - fork;
		if (off > 0.0) {
			float lean = dice(own + 60.0) < 0.5 ? -0.75 : 0.75;
			float left = 1.0 - off / (long * 0.45);
			float thin = 0.1 * left;
			found = max(found, (1.0 - smoothstep(thin * 0.5, thin, abs(beside - bends(fork, own) - off * lean - bends(off, own + 7.0) * 0.6))) * step(0.02, left));
		}
	}
	return found;
}

// Metres from the middle to the broken edge of the hole that way: straight edges with corners between them.
float edge_at(vec2 at) {
	float n = (atan(at.y, at.x) / 6.2831853 + 0.5) * 11.0;
	float a = floor(n);
	return hole_size * mix(0.74, 1.2, mix(dice(a + 80.0), dice(mod(a + 1.0, 11.0) + 80.0), n - a));
}

void fragment() {
	float r = length(p);
	float run = clamp(age / open_time, 0.0, 1.0);
	float open = 1.0 - (1.0 - run) * (1.0 - run);
	float reach = crack_size * open;
	float edge = edge_at(p) * mix(0.4, 1.0, open);
	float hole = 1.0 - smoothstep(edge - 0.05, edge, r);
	float crack = crack_at(p, reach) * (1.0 - hole);
	// Loosened ground round the hole, and the broken edges on the side the light falls on.
	float burnt = (1.0 - smoothstep(edge, edge + 0.8, r + (texture(noise_tex, p * 0.5 + seed).r - 0.5) * 0.7)) * 0.5 * open;
	vec2 up = p + vec2(-0.05, -0.07);
	float lip = clamp(max(crack_at(up, reach), 1.0 - smoothstep(edge_at(up) * mix(0.4, 1.0, open) - 0.05, edge_at(up) * mix(0.4, 1.0, open), length(up))) - max(crack, hole), 0.0, 1.0);
	vec4 acc = vec4(scorch_color.rgb * burnt, burnt);
	acc = over(vec4(lip_color.rgb, 1.0) * lip * 0.6, acc);
	acc = over(vec4(scorch_color.rgb * 0.6, 1.0) * crack, acc);
	// Down in the hole the wall on the far side shows, in layers, until it is too deep to see.
	vec2 low = p + vec2(0.0, 0.62);
	float wall = smoothstep(edge_at(low) * 0.8, edge_at(low) * 1.25, length(low - vec2(0.0, 0.62) * 2.0));
	wall *= 0.75 + 0.25 * step(0.5, fract(p.y * 3.5 + texture(noise_tex, p * 0.6 + seed).b));
	acc = over(vec4(mix(scorch_color.rgb * 0.4, wall_color.rgb, wall), 1.0) * hole, acc);
	float hot = 1.0 - smoothstep(0.25, 1.0, age / glow_time);
	float flicker = 0.7 + 0.3 * texture(noise_tex, vec2(floor(clock * jumps * 0.5) * 0.137, seed)).b;
	float glow = max(crack * crack, hole * smoothstep(0.45, 1.0, r / max(edge, 0.01)) * 0.7) * hot * flicker;
	acc = over(vec4(mix(rim_color.rgb, bolt_color.rgb, glow) * glow, glow * 0.75), acc);
	float shine = exp(-max(r - edge, 0.0) / 0.5) * (1.0 - hole) * hot * hot * 0.45 * open;
	acc = over(vec4(rim_color.rgb * shine, shine * 0.35), acc);
	acc *= 1.0 - smoothstep(0.7, 1.0, age / life);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
