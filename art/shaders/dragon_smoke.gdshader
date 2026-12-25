shader_type spatial;
// One puff of the Black Dragon's smoke (DragonSmoke): round, torn by noise more and more as it ages, lit from above and
// at first from the fire inside it. Turned to the camera; COLOR is the particle's own.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform float thick : hint_range(0.0, 1.0) = 0.72;

varying float life;
varying float chance;

void vertex() {
	life = INSTANCE_CUSTOM.y;
	chance = fract(INSTANCE_CUSTOM.x * 0.731 + float(INSTANCE_ID) * 0.618);
	float size = length(MODEL_MATRIX[0].xyz);
	float turn = INSTANCE_CUSTOM.x;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * vec4((VIEW_MATRIX * MODEL_MATRIX[3]).xyz + vec3(at, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 spot = p * 0.17 + chance * vec2(3.1, 7.7);
	float cloud = texture(noise_map, spot + vec2(0.0, life * 0.08)).r;
	float torn = texture(noise_map, spot * 1.9 - vec2(life * 0.1, 0.0)).a;
	float dense = 1.05 - r - (cloud * 0.55 + torn * 0.35) * mix(0.55, 1.35, life);
	float shown = smoothstep(0.0, 0.4, dense);
	// The side that is up is paler: height from the noise and from the ball it is.
	float above = texture(noise_map, spot + vec2(0.0, 0.035)).r;
	float lit = clamp(0.45 - p.y * 0.35 + (cloud - above) * 3.0, 0.0, 1.0);
	vec3 color = COLOR.rgb * mix(0.55, 1.75, lit);
	color += glow_color.rgb * (1.0 - smoothstep(0.0, 0.4, life)) * smoothstep(0.2, 0.8, dense) * 0.8;
	ALBEDO = color;
	ALPHA = shown * thick * smoothstep(0.0, 0.08, life) * (1.0 - smoothstep(0.55, 1.0, life));
}
