shader_type spatial;
// Soft neon trail on a flattened tube: a light core where the tube faces the camera, the glow
// colour towards its edges, added to what is behind. Strength along the trail comes from the
// vertex colour's alpha (1 at the sword, 0 at the far end). SkillAreaFx builds the tube and sets
// the colours.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 glow_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.97, 1.0, 1.0);
// Higher is a thinner core; strength of the core and of the edge glow.
uniform float core_power = 3.0;
uniform float core_strength = 0.6;
uniform float glow_strength = 0.5;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: a dimmer trail.
uniform float flicker = 1.0;

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float core = pow(facing, core_power) * core_strength;
	float edge = (1.0 - facing * 0.6) * glow_strength;
	float k = COLOR.a * fade * mix(0.6, 1.0, flicker);
	ALBEDO = (glow_color.rgb * edge + core_color.rgb * core) * k;
}
