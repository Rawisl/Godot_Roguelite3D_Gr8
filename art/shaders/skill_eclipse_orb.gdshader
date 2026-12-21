shader_type spatial;
// The charge ball of Eclipse over the fox, a little sun being pressed: a dark heart, a shell of white gold
// that swirls round it and a bright rim. `charge` (0 to 1) makes it brighter and busier; `squeeze` (0 to 1)
// draws the light into the heart just before the burst. game_time comes from the effect.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 ring_color : source_color = vec4(1.0, 0.71, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform vec4 dark_color : source_color = vec4(0.13, 0.08, 0.06, 1.0);
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float squeeze : hint_range(0.0, 1.0) = 0.0;
uniform float game_time = 0.0;

varying vec3 v_at;

void vertex() {
	v_at = normalize(VERTEX);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float speed = game_time * (3.0 + 6.0 * charge);
	float swirl = sin(v_at.y * 9.0 + atan(v_at.z, v_at.x + 0.00001) * 3.0 + speed)
			* sin(v_at.x * 7.0 - speed * 0.7);
	float shell = smoothstep(0.15, 0.85, swirl * 0.5 + 0.5);
	vec3 col = mix(dark_color.rgb, ring_color.rgb, shell * (0.45 + 0.55 * charge));
	col = mix(col, core_color.rgb, shell * shell * charge);
	col = mix(col, core_color.rgb, pow(1.0 - facing, 2.0));
	col = mix(col, mix(dark_color.rgb, core_color.rgb, pow(facing, 6.0)), squeeze);
	ALBEDO = col;
}
