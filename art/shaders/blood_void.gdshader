shader_type spatial;
// The flesh of what lives under the black spots: black, violet only along its edges, with veins of magenta that run out
// to the ends of its fingers.
render_mode unshaded, cull_back, fog_disabled;

uniform vec4 body_color : source_color = vec4(0.05, 0.02, 0.085, 1.0);
uniform vec4 lit_color : source_color = vec4(0.23, 0.12, 0.33, 1.0);
uniform vec4 vein_color : source_color = vec4(0.72, 0.08, 0.42, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.55, 0.8, 1.0);
uniform float per_metre = 2.3;
// Set by the script.
uniform float clock = 0.0;
uniform float power = 1.0;

varying vec3 at;
varying vec3 facing;
varying float high;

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
	at = VERTEX;
	facing = abs(NORMAL);
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float light = dot(NORMAL, normalize((VIEW_MATRIX * vec4(0.4, 1.0, 0.45, 0.0)).xyz)) * 0.5 + 0.5;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec2 p = (facing.x > facing.z ? at.zy : at.xy) * per_metre * vec2(1.6, 0.6);
	p.x += noise(p * 1.4) * 0.6;
	float vein = 1.0 - smoothstep(0.03, 0.1, abs(noise(p) - 0.5));
	float wave = pow(0.5 + 0.5 * sin(high * 3.5 - clock * 7.0), 2.0);
	vec3 color = mix(body_color.rgb, lit_color.rgb, smoothstep(0.45, 1.0, light));
	color = mix(color, vein_color.rgb, clamp(edge * 0.55 + vein * (0.35 + 0.65 * wave) * power, 0.0, 1.0));
	ALBEDO = mix(color, hot_color.rgb, vein * wave * wave * 0.5 * power);
}
