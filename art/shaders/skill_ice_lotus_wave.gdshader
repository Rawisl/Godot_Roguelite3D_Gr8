shader_type spatial;
// The cold wave of Ice Lotus: a flat square as wide as the burst, so the tips of its front sit exactly on the
// burst's radius. The front is shaped like opening petals, not a plain circle, with a thin frost mist behind it
// that stays a moment and goes. `life` is the share of its time gone; the effect drives it.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 ice_color : source_color = vec4(0.5, 0.82, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform float petals = 8.0;
// How deep the notches between the petals are, as a share of the radius.
uniform float notch = 0.14;
// Share of the life in which the front reaches the radius.
uniform float run_share : hint_range(0.1, 1.0) = 0.4;
uniform float life = 0.0;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise2(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float run = clamp(life / run_share, 0.0, 1.0);
	float front = 1.0 - pow(1.0 - run, 3.0);
	// Round petals with their tips at 1.
	float lobe = 1.0 - notch * (1.0 - pow(abs(cos(a * petals * 0.5)), 0.5));
	float edge = front * lobe;
	float fade = 1.0 - smoothstep(run_share, 1.0, life);
	float behind = edge - r;
	float line = smoothstep(-0.012, 0.0, behind) * (1.0 - smoothstep(0.025, 0.05, behind));
	float frost = smoothstep(0.0, 0.01, behind) * (1.0 - smoothstep(0.0, 0.3, behind)) * (0.35 + 0.65 * noise2(p * 16.0));
	float mist = step(r, edge) * noise2(p * 6.0 + life) * 0.2;
	float alpha = max(line * (1.0 - smoothstep(run_share, run_share + 0.25, life)), max(frost * 0.55, mist)) * fade;
	ALBEDO = mix(ice_color.rgb, core_color.rgb, max(line, frost * 0.6));
	ALPHA = clamp(alpha, 0.0, 1.0);
}
