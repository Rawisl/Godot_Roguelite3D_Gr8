shader_type spatial;
// The road of a lane: a paler strip of ground with an edge line on both sides and arrows that point
// the way the enemies walk. UV.x runs across the road, UV.y in metres along it (LaneRoad).
render_mode cull_disabled, specular_disabled;

uniform vec4 road_color : source_color = vec4(0.4, 0.37, 0.43, 1.0);
uniform vec4 edge_color : source_color = vec4(0.58, 0.51, 0.66, 1.0);
uniform vec4 arrow_color : source_color = vec4(0.54, 0.46, 0.62, 1.0);
// Width of an edge line and of an arrow's arm, as a share of the road's width.
uniform float edge_width : hint_range(0.0, 0.5) = 0.05;
uniform float arrow_width : hint_range(0.0, 0.5) = 0.28;
// Metres from one arrow to the next, how long its tip is and how thick its arms are.
uniform float arrow_gap = 5.0;
uniform float arrow_length = 1.2;
uniform float arrow_thickness = 0.55;

void fragment() {
	float across = abs(UV.x - 0.5);
	float along = mod(UV.y + across / max(arrow_width, 0.001) * arrow_length, arrow_gap);
	float arrow = step(across, arrow_width) * step(along, arrow_thickness);
	float edge = step(0.5 - edge_width, across);
	ALBEDO = mix(mix(road_color.rgb, arrow_color.rgb, arrow), edge_color.rgb, edge);
	ROUGHNESS = 1.0;
}
