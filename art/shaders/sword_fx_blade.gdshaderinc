// The quad of what lies on the blade of an element's sword (sword_blade.gd): it faces the camera and lies along the
// blade. The node's own Y axis is the blade; guard_y and tip_y are its ends in the node's units.
// fragment() gets `at`, metres beside the blade and along it from the guard, blade_length, `up` (the way up in
// those axes), lag_a and lag_b (how far behind the blade the air round the guard and the tip still is) and
// over_floor. The shader must have skip_vertex_transform.
uniform float guard_y = 0.35;
uniform float tip_y = 1.35;
// Metres the quad reaches past the blade on every side, set by the script to hold all that is drawn on it.
uniform float reach = 0.55;
// Metres the quad is drawn nearer to the camera, so the blade's own mesh does not cover it.
uniform float pull = 0.1;
uniform vec3 lag_guard = vec3(0.0);
uniform vec3 lag_tip = vec3(0.0);
// 0 nothing, 1 as it always is, more while it flares up.
uniform float power = 1.0;
// World height of the ground: all of it thins out over it instead of being cut by it.
uniform float floor_y = -1000.0;

varying vec2 at;
varying float blade_length;
varying vec2 up;
varying vec2 lag_a;
varying vec2 lag_b;
varying float over_floor;

void vertex() {
	vec3 a = (MODELVIEW_MATRIX * vec4(0.0, guard_y, 0.0, 1.0)).xyz;
	vec3 b = (MODELVIEW_MATRIX * vec4(0.0, tip_y, 0.0, 1.0)).xyz;
	vec2 span = b.xy - a.xy;
	float l = length(span);
	vec2 along = l > 0.0001 ? span / l : vec2(0.0, 1.0);
	vec2 side = vec2(along.y, -along.x);
	mat3 to_view = mat3(VIEW_MATRIX);
	vec2 u = (to_view * vec3(0.0, 1.0, 0.0)).xy;
	vec2 la = (to_view * lag_guard).xy;
	vec2 lb = (to_view * lag_tip).xy;
	up = vec2(dot(u, side), dot(u, along));
	lag_a = vec2(dot(la, side), dot(la, along));
	lag_b = vec2(dot(lb, side), dot(lb, along));
	blade_length = l;
	at = vec2((UV.x * 2.0 - 1.0) * reach, mix(-reach, l + reach, UV.y));
	float on_blade = clamp(at.y, 0.0, l);
	vec3 p = mix(a, b, l > 0.0001 ? on_blade / l : 0.0);
	p.xy += side * at.x + along * (at.y - on_blade);
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		p *= 1.0 - pull / max(length(p), pull * 2.0);
	} else {
		p.z += pull;
	}
	VERTEX = p;
	over_floor = (INV_VIEW_MATRIX * vec4(p, 1.0)).y - floor_y;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float from_blade(vec2 p) {
	return length(vec2(p.x, p.y - clamp(p.y, 0.0, blade_length)));
}
