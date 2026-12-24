shader_type spatial;
// A hole in the ground that is not a hole in the ground: black all through, its lips drawn back like a wound, veins running
// off into the soil. open_share 0 is a closed slit, 1 the whole mouth.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 rim_color : source_color = vec4(0.72, 0.08, 0.42, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.55, 0.8, 1.0);
uniform vec4 deep_color : source_color = vec4(0.012, 0.0, 0.018, 1.0);
uniform float veins = 13.0;
// Set by the script.
uniform float open_share = 1.0;
uniform float clock = 0.0;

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
	vec2 p = UV * 2.0 - 1.0;
	// It tears open lengthwise first, then across.
	vec2 q = p / vec2(max(open_share, 0.02), max(min(open_share * 2.2, 1.0), 0.02));
	float turn = atan(q.y, q.x) / 6.28318 + 0.5;
	float torn = noise(vec2(turn * 17.0, clock * 0.6)) * 0.1 + noise(vec2(turn * 41.0, 4.0)) * 0.06;
	float r = length(q);
	float mouth = 0.66 + torn;
	float hole = 1.0 - smoothstep(mouth - 0.015, mouth, r);
	// Rings that sink away into it.
	float deep = smoothstep(0.0, 1.0, fract(pow(max(r, 0.001) / mouth, 0.5) * 3.0 + clock * 0.55));
	float down = hole * pow(r / mouth, 3.0) * (1.0 - smoothstep(0.05, 0.3, deep));
	float lip = (1.0 - smoothstep(0.0, 0.075, abs(r - mouth - 0.02)));
	float hot = (1.0 - smoothstep(0.0, 0.028, abs(r - mouth - 0.004)));
	float bent = (turn + 0.016 * sin(r * 13.0 + clock)) * veins;
	float off = abs(fract(bent) - 0.5) * r;
	float reach = mouth + 0.14 + 0.3 * hash(vec2(floor(bent), 3.0)) * open_share;
	float vein = (1.0 - smoothstep(0.015, 0.05, off)) * step(mouth, r) * (1.0 - smoothstep(reach - 0.12, reach, r));
	vec3 color = mix(deep_color.rgb, rim_color.rgb, clamp(down * 0.7 + lip + vein, 0.0, 1.0));
	ALBEDO = mix(color, hot_color.rgb, hot * 0.75 * open_share);
	ALPHA = clamp(max(hole, max(lip, vein * 0.85)), 0.0, 1.0) * smoothstep(0.0, 0.05, open_share);
}
