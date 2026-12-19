shader_type spatial;
// The decoy: a ghost of the commander drawn as a pale, glassy figure, brighter at its rim, with faint
// scan lines moving up it (by height in the world, so they run the same over every part of the model). grow swells it when it bursts; fade makes it come in and go out. game_time
// moves the lines, so they hold on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.97, 0.94, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.62, 0.5, 1.0, 1.0);
// Scan lines per two metres of height.
uniform float line_count = 14.0;
uniform float line_speed = 0.8;
uniform float body_alpha = 0.16;
uniform float game_time = 0.0;
uniform float grow = 1.0;
uniform float fade = 1.0;

varying float world_height;

void vertex() {
	VERTEX *= grow;
	world_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float lines = 0.5 + 0.5 * sin(world_height * line_count * 0.5 - game_time * line_speed * 6.2831853);
	float shimmer = 0.85 + 0.15 * sin(game_time * 5.0);
	float a = (body_alpha + rim * 0.8) * mix(0.6, 1.0, lines) * shimmer * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, rim) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
