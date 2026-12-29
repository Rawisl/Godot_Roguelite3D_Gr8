shader_type spatial;
// The crystal over a stone beside a lane. INSTANCE_CUSTOM: x metres along the lane the stone stands, y where along it
// the fire has to come to wake it. Awake, it flares as the pulse of lane_glow passes.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://art/shaders/lane_catch.gdshaderinc"

uniform vec4 color : source_color = vec4(0.78, 0.35, 1.0, 1.0);
uniform vec4 asleep_color : source_color = vec4(0.42, 0.36, 0.52, 0.55);
// How bright the awake crystal is.
uniform float strength : hint_range(0.0, 2.0) = 1.0;
// The same as in lane_glow.
uniform float pulse_gap = 9.0;
uniform float pulse_speed = 7.0;
// Metres the awake crystal rises and sways.
uniform float rise = 0.25;
uniform float sway = 0.06;

varying float along;
varying float lights_at;

void vertex() {
	along = INSTANCE_CUSTOM.x;
	lights_at = INSTANCE_CUSTOM.y;
	VERTEX.y += caught(lights_at) * (rise + sway * sin(TIME * 2.4 + along));
}

void fragment() {
	float behind = mod(TIME * pulse_speed - along, pulse_gap) / pulse_gap;
	float awake = caught(lights_at);
	float bright = strength * (0.9 + 0.7 * pow(1.0 - behind, 3.0) + blaze(lights_at));
	ALBEDO = mix(asleep_color.rgb, color.rgb * bright, awake);
	ALPHA = mix(asleep_color.a, 1.0, awake);
}
