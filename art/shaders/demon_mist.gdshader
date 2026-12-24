shader_type spatial;
// A breath of mist (demon_mist.gd): a 1 x 1 plane laid out as a vault that comes down from a mouth onto a strip along +Z
// and runs on to its end. Local metres, the strip starting at the origin.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.01, 0.05, 1.0);
// Set by the script.
uniform vec3 mouth = vec3(0.0, 4.0, 5.0);
uniform float reach = 12.0;
uniform float width = 2.2;
uniform float front = 1.0;
uniform float fade = 1.0;
uniform float flow = 0.0;
// Metres its end is drawn aside while it turns.
uniform float bend = 0.0;
// Metres it is wide at the mouth, and how much of its length it spends coming down.
uniform float mouth_width = 0.7;
uniform float fall_share : hint_range(0.1, 0.9) = 0.4;
// Height of the vault over half its width.
uniform float vault = 0.8;
uniform float density : hint_range(0.0, 1.0) = 0.88;

// Side to side from -1 to 1, and from the mouth at 0 to the end at 1.
varying vec2 at;
varying float along;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = vec2(UV.x * 2.0 - 1.0, UV.y);
	float fall = clamp(at.y / fall_share, 0.0, 1.0);
	float landing = mix(mouth.z, reach, 0.4);
	float ahead = at.y < fall_share ? mix(mouth.z, landing, fall) : mix(landing, reach, (at.y - fall_share) / (1.0 - fall_share));
	float side = 0.5 * mix(mouth_width, width, smoothstep(0.0, 1.0, fall));
	float height = max(mouth.y, 0.0) * (1.0 - fall * fall) + sqrt(max(1.0 - at.x * at.x, 0.0)) * side * vault + 0.1;
	along = at.y * (abs(reach - mouth.z) + mouth.y);
	VERTEX = vec3(mouth.x * (1.0 - fall) + at.x * side + bend * at.y * at.y, height, ahead);
}

void fragment() {
	vec2 p = vec2(at.x * 1.5, along * 0.6 - flow * 0.6);
	float smoke = noise(p * 1.3) * 0.65 + noise(p * 3.1 + 7.0) * 0.35;
	float in_side = 1.0 - abs(at.x) + (smoke - 0.5) * 0.7;
	float body = smoothstep(0.0, 0.5, in_side);
	float dense = smoothstep(0.4, 0.95, in_side);
	float hot = smoothstep(0.55, 0.75, smoke) * smoothstep(0.75, 1.1, in_side);
	float come = 1.0 - smoothstep(front * 1.15 - 0.15, front * 1.15, at.y + (smoke - 0.5) * 0.08);
	// It tears open where it is thin first.
	float thin = (1.0 - fade) * 1.25;
	float left = smoothstep(thin - 0.25, thin + 0.05, smoke);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, dense);
	ALBEDO = mix(color, core_color.rgb, hot * 0.7);
	ALPHA = body * come * left * density * mix(0.7, 1.0, dense);
}
