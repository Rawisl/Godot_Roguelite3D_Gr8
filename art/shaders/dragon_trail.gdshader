shader_type spatial;
// The one long burning trail the Black Dragon leaves as it chases (DragonTrail). UV.x: metres along it. UV.y: 0 to 1
// across. UV2.x: the second its fire gets there. Before that it glows red, then it bursts alight and burns out from its
// oldest end.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/dragon_crust.gdshaderinc"

uniform vec4 red : source_color = vec4(1.0, 0.149, 0.243, 1.0);
// Set by the script: seconds, seconds of red before the fire, seconds the fire lies, metres wide.
uniform float clock = 0.0;
uniform float warned = 0.4;
uniform float lies = 3.0;
uniform float wide = 3.0;

varying vec3 place;
varying float when;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	when = UV2.x;
}

void fragment() {
	float age = clock - when;
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	float left = clamp((lies - age) / 0.7, 0.0, 1.0);
	// It draws in from its sides as it dies.
	float depth = across * wide * 0.5 - (1.0 - left) * wide * 0.4;
	vec4 ground = dragon_crust(place.xz, depth, left, clock, normalize(CAMERA_POSITION_WORLD - place));
	float lit = 1.0 - smoothstep(0.0, 0.35, age);
	ground.rgb += rim_color.rgb * lit * (1.0 - smoothstep(0.0, 0.9, 1.0 - across)) * 0.7;
	ground.a *= step(0.0, age) * step(age, lies);
	// Not lit yet: red, brighter the nearer the fire is.
	float near = clamp(1.0 + age / warned, 0.0, 1.0) * step(age, 0.0);
	float line = 1.0 - smoothstep(0.05, 0.16, across * wide * 0.5);
	vec4 warning = vec4(red.rgb, near * mix(0.3 + 0.25 * near, 0.95, line));
	ALBEDO = mix(ground.rgb, warning.rgb, step(age, 0.0));
	ALPHA = mix(ground.a, warning.a, step(age, 0.0));
}
