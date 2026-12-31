shader_type spatial;
// The light goes out of the world under the storm (thunder_storm.gd): one quad over the whole view that is drawn after everything solid and
// before every effect, so lightning, telegraphs and rings stay as bright as they are. Round the commander it is lighter.
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float dusk : hint_range(0.0, 1.0) = 1.0;
// 1 as lightning breaks out of the storm.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dusk_color : source_color = vec4(0.42, 0.40, 0.66, 1.0);
uniform vec4 lit_color : source_color = vec4(0.84, 0.82, 1.0, 1.0);
// Where the commander stands in the world, and how far the light reaches, as shares of the screen's height.
uniform vec3 middle = vec3(0.0);
uniform vec2 reach = vec2(0.12, 0.62);

varying flat vec2 spot;

void vertex() {
	vec4 at = PROJECTION_MATRIX * VIEW_MATRIX * vec4(middle, 1.0);
	spot = at.xy / max(at.w, 0.001);
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

void fragment() {
	vec2 off = (SCREEN_UV * 2.0 - 1.0 - spot) * 0.5 * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec3 shade = mix(lit_color.rgb, dusk_color.rgb, smoothstep(reach.x, reach.y, length(off)));
	ALBEDO = mix(vec3(1.0), shade, dusk * (1.0 - flash * 0.35));
}
