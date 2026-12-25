shader_type spatial;
// Blood thrown up by a blow (BloodSplash): sixteen frames of a sheet that tears into strings and drops, turned to the camera.
// R of the frames is how thick it is, G the light on it, A where it is.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform sampler2D frames : filter_linear_mipmap, repeat_disable;
// Set by the script: the frame, -1 to mirror it, how it is turned, and 1 to stand on its lower edge.
uniform float frame = 0.0;
uniform float mirror = 1.0;
uniform float roll = 0.0;
uniform float stands = 0.0;
uniform float seed = 0.0;
// How fine its surface is: a big splash has more on it than a small one.
uniform float detail = 0.8;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = VERTEX.xy + vec2(0.0, 0.43 * stands);
	corner = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * corner;
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * 0.6;
	POSITION = PROJECTION_MATRIX * (middle + vec4(corner * size, 0.0, 0.0));
}

void fragment() {
	vec2 uv = vec2(mirror > 0.0 ? UV.x : 1.0 - UV.x, UV.y);
	float at = clamp(floor(frame), 0.0, 15.0);
	vec4 now = texture(frames, (uv + vec2(mod(at, 4.0), floor(at / 4.0))) / 4.0);
	vec4 deep = texture(flow_map, uv * detail + seed);
	float light = clamp(now.g + (deep.b - 0.55) * 0.75 * smoothstep(0.0, 0.5, now.r), 0.0, 1.0);
	vec3 color = mix(ink_color.rgb, glow_color.rgb * 0.85, smoothstep(0.12, 0.72, light));
	// Where it is thin, light comes through.
	color = mix(color, glow_color.rgb * 1.15, (1.0 - now.r) * 0.35);
	ALBEDO = color + core_color.rgb * smoothstep(0.78, 1.0, now.g) * deep.b * gloss;
	// Holes open in it.
	ALPHA = now.a * smoothstep(16.0, 13.0, frame) * smoothstep(0.0, 0.12, deep.b + 0.95 - frame * 0.07 + now.r * 0.3);
}
