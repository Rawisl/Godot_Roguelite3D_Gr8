shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The blue soul fire: of a soul lamp, of a dead demon, by the commander and on what a burst lamp sets alight. One quad that stands upright and turns to the camera, with a soft halo. `falter` is 1 while
// the lamp is about to go out.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(0.93, 1.0, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.25, 0.81, 1.0, 1.0);
uniform vec4 halo_color : source_color = vec4(0.16, 0.5, 0.75, 1.0);
uniform float strength = 1.0;
uniform float rise = 0.7;
uniform float falter : hint_range(0.0, 1.0) = 0.0;

// So that no two flames lick alike.
varying float own;

void vertex() {
	own = fract(dot(NODE_POSITION_WORLD.xz, vec2(0.07, 0.11)));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	// x across, y from the foot (0) to the tip (1).
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float lick = texture(grain, vec2(p.x * 0.25 + own, p.y * 0.45 - TIME * rise)).r - 0.5;
	p.x += lick * 0.55 * p.y;
	float width = 0.36 * sqrt(clamp(p.y * 6.0, 0.0, 1.0)) * (1.0 - smoothstep(0.12, 0.88 + lick * 0.3, p.y));
	float body = (1.0 - smoothstep(width * 0.35, max(width, 0.001), abs(p.x))) * smoothstep(0.02, 0.1, p.y);
	float halo = exp(-dot(vec2(p.x, (p.y - 0.36) * 1.6), vec2(p.x, (p.y - 0.36) * 1.6)) * 5.0);
	halo *= smoothstep(0.0, 0.25, 1.0 - max(abs(UV.x * 2.0 - 1.0), abs(UV.y * 2.0 - 1.0)));
	float beat = mix(1.0, 0.62 + 0.38 * sin(TIME * 6.0) * sin(TIME * 2.3), falter);
	ALBEDO = (mix(edge_color.rgb, core_color.rgb, smoothstep(0.35, 1.0, body)) * body + halo_color.rgb * halo * 0.6) * strength * beat;
}
