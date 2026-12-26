shader_type spatial;
// The flames that stand on the burning strip (fire_ground.gd): one mesh of cards that all face the camera, so
// they read from above and from behind alike. Every corner of a card lies at the flame's foot; UV.x (-1..1) and
// UV.y (0..1) spread it. UV2.x is the flame's size, UV2.y a number of its own.
// A flame shoots up as the wave passes its foot, settles, and sinks when the strip goes out.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/fire_sword.gdshaderinc"
#include "res://art/shaders/fire_sword_ground.gdshaderinc"

// Metres across and up of the biggest flame.
uniform vec2 flame_size = vec2(0.95, 1.35);
// How far the cards lean toward the camera when it looks down on them.
uniform float face_up : hint_range(0.0, 1.0) = 0.45;
uniform float strength = 1.0;

varying vec2 at;
varying flat float own;
varying flat float hot;
varying flat float left;

void vertex() {
	at = UV;
	own = UV2.y + seed + float(INSTANCE_ID) * 0.23;
	float burnt = burning_for(VERTEX.x, VERTEX.z);
	hot = fresh(burnt);
	left = still_burning(UV2.y);
	float grown = smoothstep(0.0, 0.12, burnt) * (0.85 + hot * 0.7) * left;
	float beat = 0.88 + 0.12 * sin(clock * (5.0 + UV2.y * 4.0) + UV2.y * 40.0);
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, face_up));
	vec3 spread = side * UV.x * flame_size.x * 0.5 * mix(0.6, 1.0, grown) + up * UV.y * flame_size.y * beat * grown;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * spread * UV2.x * step(0.001, grown);
}

void fragment() {
	float y = at.y;
	float sway = texture(noise_tex, vec2(own * 3.7 + at.x * 0.09, y * 0.28 - clock * 0.75)).r - 0.5;
	float tear = texture(noise_tex, vec2(own * 1.9 + at.x * 0.3, y * 0.5 - clock * 1.25)).b;
	float x = at.x + sway * 1.5 * y;
	float wide = 0.74 * pow(max(1.0 - y, 0.0), 0.75) * smoothstep(-0.25, 0.22, y);
	float body = 1.0 - abs(x) / max(wide, 0.01);
	float heat = body * 0.8 + (tear - 0.5) * 0.75 - y * 0.3 + 0.14 + hot * 0.2;
	float a = smoothstep(0.08, 0.3, heat) * smoothstep(-0.1, 0.12, body) * smoothstep(0.0, 0.1, y);
	a *= mix(0.75, 1.0, left) * strength;
	ALBEDO = fire_ramp(min(heat, 0.92 + hot * 0.2)) * a * brightness;
	ALPHA = a * 0.72;
}
