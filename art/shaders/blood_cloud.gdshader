shader_type spatial;
// One puff of a cloud of blood thick enough to hide a body (BloodCloud): turned to the camera, lit from above, black in its
// folds, its edge drawn out in wisps. INSTANCE_CUSTOM: x how much of it is there, y a number of its own.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform sampler2D wisps : filter_linear_mipmap, repeat_disable;
// Set by the script.
uniform float clock = 0.0;

varying vec2 own;
varying float turn;

void vertex() {
	own = INSTANCE_CUSTOM.xy;
	turn = own.y * 6.28318 + clock * (own.y - 0.5) * 2.4;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * MODEL_MATRIX[3] + vec4(corner * size * 1.75, 0.0, 0.0));
}

void fragment() {
	float kind = floor(own.y * 3.99);
	vec4 flow = flowing(UV * 0.6 + own.y * 5.0, vec2(0.0, clock * 0.35));
	vec2 bent = clamp(UV + flow.xy * 0.05, 0.01, 0.99);
	vec4 wisp = texture(wisps, (bent + vec2(mod(kind, 2.0), floor(kind / 2.0))) * 0.5);
	vec2 slope = (wisp.rg - 0.5) * 2.0 + flow.xy * 0.45;
	slope = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * slope;
	float light = clamp(0.42 + slope.x * 0.35 - slope.y * 0.6, 0.0, 1.0);
	vec3 color = mix(ink_color.rgb * 0.8, glow_color.rgb * 0.62, smoothstep(0.2, 0.95, light));
	ALBEDO = mix(color, core_color.rgb, pow(light, 8.0) * 0.18);
	ALPHA = clamp(wisp.b * 1.7 - (1.0 - own.x) * 1.7, 0.0, 1.0) * 0.95;
}
