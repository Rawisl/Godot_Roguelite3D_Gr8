shader_type spatial;
// A dragon's breath (demon_breath.gd): one sheet that leaves the mouth as a narrow jet, comes down and spreads over the
// ground of the blow, a strip or a cone along +Z. Bright core, body, ragged dark smoke at the sides. Local metres.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.02, 0.13, 1.0);
// Set by the script. half_arc above 0 makes it a cone, else half_width counts.
uniform vec3 mouth = vec3(0.0, 2.0, 1.0);
uniform float reach = 10.0;
uniform float half_width = 1.4;
uniform float half_arc = 0.0;
uniform float throat = 0.35;
uniform float flow = 0.0;
// 0 to 1 as it runs out to the end, and again as it lets go of the mouth.
uniform float share = 0.0;
uniform float gone = 0.0;
// Share of its length at which it touches the ground, and the metres it stays over it.
uniform float touch : hint_range(0.05, 1.0) = 0.6;
uniform float ground_lift = 0.3;
uniform float bulge = 0.4;
uniform float ragged : hint_range(0.0, 1.0) = 0.5;

varying vec2 at;

void vertex() {
	// at.x: -1 to 1 across. at.y: 0 at the mouth to 1 at the far end.
	at = vec2(VERTEX.x * 2.0, VERTEX.z + 0.5);
	float ahead = mix(min(mouth.z * 0.8, reach * 0.5), reach, at.y);
	vec2 ground = vec2(at.x * half_width, ahead);
	float wide = half_width;
	if (half_arc > 0.0) {
		ground = vec2(sin(at.x * half_arc), cos(at.x * half_arc)) * ahead;
		wide = ahead * sin(min(half_arc, 1.4));
	}
	float down = smoothstep(0.0, touch, at.y);
	vec2 flat_at = mix(vec2(mouth.x + at.x * throat, mouth.z), ground, down);
	float dome = sqrt(max(1.0 - at.x * at.x, 0.0)) * min(mix(throat, wide, down) * bulge, 1.0);
	VERTEX = vec3(flat_at.x, mix(mouth.y, ground_lift, down) + dome, flat_at.y);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float rough = noise(vec2(at.x * 2.5, at.y * 7.0 - flow)) * 0.65 + noise(vec2(at.x * 6.0, at.y * 15.0 - flow * 1.7)) * 0.35 - 0.5;
	float off = abs(at.x) + rough * ragged;
	float hot = 1.0 - smoothstep(0.1, 0.5, off + at.y * 0.15);
	float body = 1.0 - smoothstep(0.45, 0.72, off);
	float smoke = 1.0 - smoothstep(0.72, 1.0, off);
	// The front runs out, then the near end lets go of the mouth.
	float along = at.y + rough * 0.15;
	float front = share * 1.4;
	float drawn = 1.0 - smoothstep(front - 0.2, front, along);
	float back = gone * 1.5;
	drawn *= smoothstep(back - 0.3, back - 0.1, along);
	drawn *= (1.0 - smoothstep(0.9, 1.0, abs(at.x))) * (1.0 - smoothstep(0.88, 1.0, at.y));
	vec3 color = mix(ink_color.rgb, glow_color.rgb, body);
	ALBEDO = mix(color, core_color.rgb, hot);
	ALPHA = max(body * 0.9, smoke * 0.6) * drawn;
}
