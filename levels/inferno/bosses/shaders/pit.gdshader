shader_type spatial;
// The ground burnt open, after the hole the laser cannon burns (tower_laser_hole on week16/tower-skills): a dark
// pit with glowing cracks and a molten rim. `spread` opens it from the middle out, `heat` over one makes it flare.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float radius = 5.0;
uniform float spread = 0.0;
uniform float heat = 0.4;
uniform float fade = 1.0;
varying vec2 spot;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), s.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), s.x), s.y);
}
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float ragged = 0.07 * noise(spot * 2.2) + 0.05 * noise(spot * 5.0);
	float r = length(spot) / radius + ragged;
	float open = max(spread, 0.001);
	float inside = 1.0 - smoothstep(open - 0.03, open, r);
	float rim = smoothstep(open - 0.2, open - 0.03, r) * inside;
	float n = noise(spot * 1.5 + vec2(0.0, TIME * 0.25));
	float fine = noise(spot * 3.6 + vec2(TIME * 0.3, 7.0));
	float crack = max(1.0 - smoothstep(0.0, 0.075, abs(n - 0.5)), (1.0 - smoothstep(0.0, 0.06, abs(fine - 0.5))) * 0.6);
	float glow = 0.3 * smoothstep(0.24, 0.0, abs(n - 0.5));
	float hot = clamp((rim * (0.55 + 0.7 * n) + (crack * 0.85 + glow) * inside) * (0.45 + 0.75 * heat), 0.0, 1.0);
	vec3 molten = mix(vec3(0.75, 0.07, 0.01), mix(vec3(1.0, 0.36, 0.06), vec3(1.0, 0.84, 0.48), hot * hot), smoothstep(0.1, 0.6, hot));
	ALBEDO = mix(vec3(0.028, 0.01, 0.008), molten, smoothstep(0.02, 0.5, hot) * mix(0.3, 1.0, fade));
	ALPHA = inside * mix(0.93, 1.0, hot) * smoothstep(0.0, 0.4, fade);
}
