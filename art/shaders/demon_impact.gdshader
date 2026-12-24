shader_type spatial;
// Ground of a demon's blow as it lands (DemonImpact): flash at the contact point, a shock ring running to the edge of
// the blow's own shape, branching cracks that fade. Local metres, the shape along +Z like telegraph_ring.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// 0 circle, 1 cone, 2 strip.
uniform int shape = 0;
uniform float reach = 3.0;
uniform float half_arc = 3.1415927;
uniform float box_width = 1.0;
uniform float seed = 0.0;
uniform float strength = 1.0;
// 0 to 1 over the ring's run, and 1 to 0 over the whole effect.
uniform float wave = 0.0;
uniform float fade = 1.0;
// Metres.
uniform float ring_width = 0.55;
uniform float crack_width = 0.07;
uniform float flash_size = 1.3;
uniform float cracks_per_turn = 9.0;
uniform float crack_glow_time : hint_range(0.0, 1.0) = 0.45;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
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

// Metres inside the shape's edge, negative outside.
float depth_in(vec2 p) {
	float r = length(p);
	if (shape == 1) {
		float off = half_arc - abs(atan(p.x, p.y));
		return min(reach - r, r * sin(clamp(off, -1.5708, 1.5708)));
	}
	if (shape == 2) {
		return min(min(p.y, reach - p.y), box_width * 0.5 - abs(p.x));
	}
	return reach - r;
}

// Metres to the nearest crack.
float crack_gap(vec2 p) {
	if (shape == 2) {
		float middle = (noise(vec2(p.y * 1.7, seed)) - 0.5) * box_width * 0.7;
		float side = abs(p.x - middle);
		float cell = floor(p.y / 0.9);
		float lean = hash(vec2(cell, seed)) > 0.5 ? 1.0 : -1.0;
		float along = fract(p.y / 0.9) * 0.9 - 0.2;
		float branch = abs(along - (p.x - middle) * lean * 0.6);
		return min(side, (p.x - middle) * lean > 0.0 ? branch : 9.0);
	}
	float r = length(p);
	float turn = atan(p.x, p.y) / 6.2831853 + (noise(vec2(r * 1.6, seed)) - 0.5) * 0.12;
	float cell = turn * cracks_per_turn;
	float id = mod(floor(cell), cracks_per_turn);
	float middle = 0.3 + 0.4 * hash(vec2(id, seed));
	float gap = abs(fract(cell) - middle) / cracks_per_turn * 6.2831853 * r;
	return r < reach * mix(0.55, 0.95, hash(vec2(id, seed + 7.0))) ? gap : 9.0;
}

void fragment() {
	float depth = depth_in(at);
	float inside = smoothstep(0.0, 0.05, depth);
	float gone = shape == 2 ? at.y : length(at);
	// Quick at first, slowing toward the edge.
	float front = (1.0 - (1.0 - wave) * (1.0 - wave)) * reach;

	float behind = front - gone;
	float ring = smoothstep(-0.06, 0.0, behind) * (1.0 - smoothstep(0.0, ring_width, behind)) * (1.0 - wave * wave);
	float passed = smoothstep(0.0, 0.1, behind);
	float thin = crack_width * mix(1.0, 0.25, gone / max(reach, 0.01));
	float gap = crack_gap(at);
	float crack = (1.0 - smoothstep(thin * 0.6, thin, gap)) * passed;
	float hot = (1.0 - smoothstep(0.0, thin * 3.0, gap)) * passed * smoothstep(1.0 - crack_glow_time, 1.0, fade);
	float flash = (1.0 - smoothstep(0.0, flash_size * (0.5 + wave), length(at))) * (1.0 - wave) * min(strength, 1.6);

	vec3 color = ink_color.rgb;
	float alpha = crack * 0.85 * min(fade * 2.0, 1.0);
	color = mix(color, glow_color.rgb, clamp(hot * 0.8, 0.0, 1.0));
	alpha = max(alpha, hot * 0.55);
	color = mix(color, glow_color.rgb, ring);
	alpha = max(alpha, ring * 0.8);
	color = mix(color, core_color.rgb, clamp(flash, 0.0, 1.0));
	alpha = max(alpha, clamp(flash, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = alpha * inside;
}
