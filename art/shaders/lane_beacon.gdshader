shader_type spatial;
// The rune over a stone beside a lane, and the shaft of light over it. INSTANCE_CUSTOM.x is how many metres along
// the lane the stone stands: it flares as the pulse of lane_glow passes. LaneGuide sets level.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.78, 0.35, 1.0, 1.0);
uniform vec4 asleep_color : source_color = vec4(0.42, 0.36, 0.52, 0.55);
// 0 asleep, 1 fully awake.
uniform float level : hint_range(0.0, 1.0) = 0.0;
// How bright the awake rune or shaft is.
uniform float strength : hint_range(0.0, 2.0) = 1.0;
// The same as in lane_glow.
uniform float pulse_gap = 9.0;
uniform float pulse_speed = 7.0;
// Height of the shaft of light in metres; 0 draws the solid rune.
uniform float shaft_height = 0.0;
// Metres the awake rune rises and sways.
uniform float rise = 0.25;
uniform float sway = 0.06;

varying float along;
varying float height;

void vertex() {
	along = INSTANCE_CUSTOM.x;
	height = VERTEX.y;
	if (shaft_height <= 0.0) {
		VERTEX.y += level * (rise + sway * sin(TIME * 2.4 + along));
	}
}

void fragment() {
	float behind = mod(TIME * pulse_speed - along, pulse_gap) / pulse_gap;
	float flare = pow(1.0 - behind, 3.0);
	if (shaft_height > 0.0) {
		ALBEDO = color.rgb;
		ALPHA = pow(clamp(0.5 - height / shaft_height, 0.0, 1.0), 1.6) * level * strength * (0.22 + 0.45 * flare);
	} else {
		ALBEDO = mix(asleep_color.rgb, color.rgb * strength * (0.9 + 0.7 * flare), level);
		ALPHA = mix(asleep_color.a, 1.0, level);
	}
}
