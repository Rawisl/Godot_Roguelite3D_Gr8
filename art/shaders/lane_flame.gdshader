shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The flame on a crystal beside a lane: a quad that stands upright and turns to the camera. INSTANCE_CUSTOM: x metres
// along the lane the crystal stands, y where along it the fire has to come to light it.

#include "res://art/shaders/lane_catch.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(0.95, 0.85, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.714, 0.043, 1.0, 1.0);
uniform float strength = 1.0;
uniform float rise = 0.9;
// How much bigger it flares up as it catches.
uniform float flare = 1.1;

varying float along;
varying float lights_at;

void vertex() {
	along = INSTANCE_CUSTOM.x;
	lights_at = INSTANCE_CUSTOM.y;
	float size = length(MODEL_MATRIX[0].xyz) * caught(lights_at) * (1.0 + flare * blaze(lights_at));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	// x across, y from the foot (0) to the tip (1).
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float lick = texture(grain, vec2(p.x * 0.25 + along * 0.17, p.y * 0.45 - TIME * rise)).r - 0.5;
	p.x += lick * 0.55 * p.y;
	float width = 0.36 * sqrt(clamp(p.y * 6.0, 0.0, 1.0)) * (1.0 - smoothstep(0.12, 0.88 + lick * 0.3, p.y));
	float body = (1.0 - smoothstep(width * 0.35, max(width, 0.001), abs(p.x))) * smoothstep(0.02, 0.1, p.y);
	vec2 q = vec2(p.x, (p.y - 0.36) * 1.6);
	float halo = exp(-dot(q, q) * 5.0) * smoothstep(0.0, 0.25, 1.0 - max(abs(UV.x * 2.0 - 1.0), abs(UV.y * 2.0 - 1.0)));
	ALBEDO = (mix(edge_color.rgb, core_color.rgb, smoothstep(0.35, 1.0, body)) * body + edge_color.rgb * halo * 0.4) * strength * (1.0 + blaze(lights_at));
}
