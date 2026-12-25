shader_type spatial;
// One wisp of blood mist, turned to the camera, with light on the side of it that looks up. Four shapes, each turned its own
// way.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D wisps : filter_linear_mipmap, repeat_disable;
uniform float density : hint_range(0.0, 2.0) = 1.0;

varying vec4 own;
varying float seed;
varying float turn;

void vertex() {
	own = COLOR;
	seed = fract(dot(MODEL_MATRIX[3].xyz, vec3(3.7, 1.3, 5.1)) * 0.13);
	turn = atan(MODEL_MATRIX[0].y, MODEL_MATRIX[0].x);
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * MODEL_MATRIX[3] + vec4(corner * size * 1.5, 0.0, 0.0));
}

void fragment() {
	float kind = floor(fract(own.r * 91.0) * 3.99);
	vec4 wisp = texture(wisps, (UV + vec2(mod(kind, 2.0), floor(kind / 2.0))) * 0.5);
	vec2 slope = (wisp.rg - 0.5) * 2.0;
	slope = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * slope;
	float light = clamp(0.55 + slope.x * 0.35 - slope.y * 0.6, 0.0, 1.0);
	ALBEDO = own.rgb * mix(0.35, 1.9, light);
	ALPHA = clamp(own.a * wisp.b * density, 0.0, 1.0);
}
