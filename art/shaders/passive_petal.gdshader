shader_type spatial;
// The flower of fox fire a cleansed body opens into: petals that stand closed and fall open with `progress`, burning away from their
// tips. Built flat: VERTEX.x across a petal, VERTEX.y along it, UV2.x its place round the flower (0 to 1), UV2.y 1 for the inner ring.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled;

uniform vec4 deep_color : source_color = vec4(0.05, 0.16, 0.75, 1.0);
uniform vec4 body_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform vec4 hot_color : source_color = vec4(0.85, 0.98, 1.0, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

// Drawn from a PassiveBatch each flower adds its own: INSTANCE_CUSTOM x to progress, y to seed.
varying vec2 v_own;

void vertex() {
	v_own = vec2(clamp(progress + INSTANCE_CUSTOM.x, 0.0, 1.0), seed + INSTANCE_CUSTOM.y);
	// The outer ring falls open first, one petal a little after the other, and the whole flower unwinds as it does.
	float late = UV2.y * 0.09 + 0.05 * (0.5 + 0.5 * sin(UV2.x * TAU * 3.0));
	float quick = 1.0 - pow(1.0 - clamp((v_own.x - late) / (1.0 - late), 0.0, 1.0), 3.0);
	float open = mix(1.5, mix(0.18, 0.75, UV2.y), quick);
	float reach = VERTEX.y * mix(0.35, 1.0, quick) * mix(1.0, 0.72, UV2.y);
	// It curls over: the further out, the flatter, and the tip turns up again.
	float lean = open - UV.y * 0.55 * quick + UV.y * UV.y * 0.7 * quick;
	float turn = (UV2.x + UV2.y * 0.0625) * TAU + v_own.y - (1.0 - quick) * 1.5;
	vec3 out_way = vec3(sin(turn), 0.0, cos(turn));
	vec3 side = vec3(cos(turn), 0.0, -sin(turn));
	float cup = VERTEX.x * VERTEX.x * 1.2;
	VERTEX = out_way * reach * cos(lean) + vec3(0.0, reach * sin(lean) + cup, 0.0) + side * VERTEX.x;
}

void fragment() {
	float fire = texture(matter, vec2(UV.x * 0.6 + UV2.x * 3.0, UV.y * 0.7 - v_own.x * 1.1)).r;
	float side = abs(UV.x * 2.0 - 1.0);
	float burnt = smoothstep(0.25, 1.0, v_own.x) * 1.15 + UV.y * 0.25 * v_own.x + side * side * 0.25;
	float left = fire + 0.18 - burnt;
	if (left < 0.0) {
		discard;
	}
	float ember = 1.0 - smoothstep(0.0, 0.14, left);
	vec3 color = mix(body_color.rgb, deep_color.rgb, clamp(UV.y * 1.1 - fire * 0.4, 0.0, 1.0));
	color = mix(color, hot_color.rgb, clamp((1.0 - UV.y) * 0.8 * (1.0 - v_own.x) + ember * 0.9 + (1.0 - side) * 0.15, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = 0.95;
}
