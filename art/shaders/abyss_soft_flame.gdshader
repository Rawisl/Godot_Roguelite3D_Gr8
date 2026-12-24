shader_type spatial;
// Fire of the abyss with no body (AbyssFire, AbyssBladeFire, AbyssBlaze in a soft look): each tongue is a card turned to the
// camera on which a flame climbs, is torn and goes to smoke. Many of them over each other make one fire. The same values
// as abyss_lick. INSTANCE_CUSTOM: x how hot it is, y its place along what burns, 0 to 1.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Metres a second the flame climbs for each metre it is tall, how wide and how tall a card is against its tongue.
uniform float climb = 1.5;
uniform float girth = 1.7;
uniform float stature = 1.35;
// How far the flame leans from side to side.
uniform float lick = 0.55;
// How much of what is behind it a flame covers: 0 only light, 1 paint.
uniform float body : hint_range(0.0, 1.0) = 0.62;
uniform float brightness : hint_range(0.0, 2.0) = 1.0;
// Set by the script: seconds, how strong it burns, and how far along it is alight.
uniform float clock = 0.0;
uniform float power = 1.0;
uniform float lit = 1.0;

varying flat float own;
varying flat float hot;
varying flat float strong;
varying float tall;

void vertex() {
	own = chance_of(float(INSTANCE_ID) + 1.0);
	hot = INSTANCE_CUSTOM.x;
	// Each swells and sinks in its own time.
	strong = power * step(INSTANCE_CUSTOM.y, lit) * (0.8 + 0.2 * sin(clock * (4.0 + own * 3.0) + own * 40.0));
	vec3 up = MODEL_MATRIX[1].xyz;
	tall = length(up) * stature * mix(0.35, 1.0, clamp(strong, 0.0, 1.3));
	float wide = length(MODEL_MATRIX[0].xyz) * girth * mix(0.5, 1.0, clamp(strong, 0.0, 1.0));
	up = normalize(up);
	vec3 look = INV_VIEW_MATRIX[2].xyz;
	vec3 side = normalize(cross(up, look) + vec3(0.0001, 0.0, 0.0));
	// Stood nearly toward the camera a flame still has some height on the picture.
	up = normalize(mix(up, normalize(cross(look, side)), 0.35));
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x * wide + up * (VERTEX.y - 0.05) * tall;
	if (strong < 0.015) {
		at = MODEL_MATRIX[3].xyz;
	}
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0));
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	float run = clock * climb / max(sqrt(tall), 0.6) + own * 17.0;
	vec2 at = vec2(UV.x * 0.42 + own * 5.3, up * 0.5 - run * 0.55);
	float roll = billow(at);
	across += (roll - 0.5) * lick * 2.0 * up + (own - 0.5) * 0.5 * up * up;
	// Bellied low down and drawn to a point.
	float girth_here = 0.78 * pow(max(up + 0.06, 0.0), 0.28) * pow(max(1.0 - up, 0.0), 0.7);
	float inside = 1.0 - abs(across) / max(girth_here, 0.001);
	float torn = wisp(vec2(UV.x * 0.34 + own * 3.1 + roll * 0.12, up * 0.24 - run * 0.6)) * 0.45 + billow(at * 1.6 + vec2(0.0, -run * 0.2)) * 0.55;
	float heat = inside * 1.05 + (torn - 0.56) * (0.6 + up * 0.95) - up * up * 0.35;
	// It comes out of nothing at its foot, uneven, never along a line.
	heat *= smoothstep(0.03, 0.22, up + (torn - 0.5) * 0.14 - abs(across) * 0.12);
	float seen = smoothstep(0.02, 0.4, heat) * clamp(strong * 1.6, 0.0, 1.0);
	float glowing = clamp(heat * (0.62 + 0.42 * hot) * mix(1.12, 0.62, up) * mix(0.75, 1.0, clamp(strong, 0.0, 1.0)), 0.0, 1.0);
	ALBEDO = burning(glowing, ink_color.rgb, glow_color.rgb, core_color.rgb) * seen * brightness;
	ALPHA = seen * mix(body, body * 0.55, smoothstep(0.45, 0.9, glowing));
}
