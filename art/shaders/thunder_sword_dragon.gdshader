shader_type spatial;
// The head of the lightning sword's dragon (thunder_dragon.tscn); see the include for its skin and what the mesh's
// colours mean.
render_mode unshaded, cull_back, shadows_disabled;

#include "res://art/shaders/thunder_sword_dragon.gdshaderinc"

// Where the jaw hangs in the skull, and how far it is open, in radians. Its corners have 1 in UV2.x (tools/thunder_dragon/join_head.gd).
uniform vec3 hinge = vec3(0.0, -0.06, -0.02);
uniform float jaw = 0.0;

varying vec3 at;
varying vec3 way;
varying vec4 what;

void vertex() {
	what = COLOR;
	at = VERTEX;
	way = NORMAL;
	VERTEX += swayed(COLOR);
	float turn = jaw * UV2.x;
	mat2 open = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec3 off = VERTEX - hinge * UV2.x;
	VERTEX = vec3(off.x, open * off.yz) + hinge * UV2.x;
	NORMAL.yz = open * NORMAL.yz;
}

void fragment() {
	vec3 sun = normalize((VIEW_MATRIX * vec4(light_way, 0.0)).xyz);
	vec3 side = abs(normalize(way));
	vec2 on = side.x > side.y ? at.zy : at.xz;
	// The roots of the mane lie in the dark.
	float deep = (1.0 - smoothstep(0.0, 0.35, what.g)) * step(0.02, what.g) * 0.6;
	vec3 bright;
	vec3 rgb = dragon_skin(normalize(NORMAL), normalize(VIEW), sun, what, on, deep, 0.0, bright);
	float left = whole(on, grown);
	if (left < 0.0 || is_window(VERTEX, (VIEW_MATRIX * vec4(rider.xyz, 1.0)).xyz, normalize(NORMAL), normalize(VIEW), FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = mix(bright, rgb, smoothstep(0.0, 0.09, left)) * brightness;
}
