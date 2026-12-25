shader_type spatial;
// A gout of bile in a cone: a bright core, dark ragged edges, thrown out from the mouth and gone from there first.
// Local metres, the cone from the origin along +Z.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script (demon_ground_sign.gd): metres, then 0 to 1 over its time, seconds, and 1 to 0 as it lets go.
uniform float reach = 3.0;
uniform float half_arc = 0.6;
uniform float share = 0.0;
uniform float age = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float run_speed = 9.0;
uniform float ragged : hint_range(0.0, 1.0) = 0.5;
// Metres from the origin to the mouth.
uniform float mouth = 0.6;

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

void fragment() {
	float r = length(at);
	float off = atan(at.x, at.y) / half_arc;
	float grain = noise(vec2(off * 3.5 + seed, r * 2.2 - age * run_speed));
	grain = mix(grain, noise(vec2(off * 8.0 - seed, r * 5.0 - age * run_speed * 1.6)), 0.35) - 0.5;
	float front = mouth + (reach - mouth) * min(share * 2.5, 1.0);
	float back = mouth + (reach - mouth) * smoothstep(0.45, 1.0, share);
	float blown = smoothstep(back - 0.5, back + 0.1, r + grain * 0.8) * (1.0 - smoothstep(front - 0.4, front, r + grain * 0.6));
	float edge = 1.0 - smoothstep(0.6, 1.0, abs(off) + grain * ragged);
	float heat = (1.0 - abs(off)) * (1.15 - 0.6 * r / reach) + grain * 0.7;
	vec3 color = mix(ink_color.rgb, glow_color.rgb, smoothstep(0.05, 0.45, heat));
	ALBEDO = mix(color, core_color.rgb, smoothstep(0.5, 0.95, heat));
	ALPHA = blown * edge * step(abs(off), 1.0) * step(r, reach) * mix(0.9, 0.55, r / reach) * fade;
}
