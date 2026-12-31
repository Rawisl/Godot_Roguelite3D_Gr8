shader_type spatial;
// An orb of the Elemental Resonance card: a clear shell that fills from below (`filled`) with threads of light that turn; the level
// of what is in it shows as a bright line. Full, it burns to its rim.
render_mode unshaded, blend_mix, cull_back, shadows_disabled;

uniform vec4 deep_color : source_color = vec4(0.4, 0.12, 0.02, 1.0);
uniform vec4 body_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform vec3 thread = vec3(0.0, 0.0, 1.0);
uniform float filled : hint_range(0.0, 1.0) = 0.0;
uniform float turn_speed = 0.35;
uniform float game_time = 0.0;
// What its speed leaves behind it, in its own space: the back of the orb is drawn out along it like the tail of a comet.
uniform vec3 tail = vec3(0.0);

varying float v_height;
// 0 on the orb to 1 at the end of its tail.
varying float v_tail;

void vertex() {
	vec3 out_way = normalize(VERTEX);
	v_height = out_way.y * 0.5 + 0.5;
	float back = max(dot(out_way, normalize(tail + vec3(0.0, 0.00001, 0.0))), 0.0);
	float drawn = back * back * back;
	// The tail narrows as it goes out, and what it shows thins out along it.
	vec3 middle = tail * drawn;
	VERTEX = mix(VERTEX, middle + VERTEX * 0.35, drawn * smoothstep(0.3, 1.5, length(tail))) + middle * 0.6;
	v_tail = drawn * smoothstep(0.2, 1.0, length(tail));
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	vec2 turn = vec2(game_time * turn_speed, game_time * turn_speed * 0.6);
	float threads = dot(texture(matter, UV * vec2(2.0, 1.0) + turn).rgb, thread) * 0.6
			+ dot(texture(matter, UV.yx * vec2(1.0, 2.0) - turn.yx).rgb, thread) * 0.6;
	float level = filled * 1.12 + sin(UV.x * TAU * 2.0 + game_time * 4.0) * 0.03 * (1.0 - filled);
	float inside = smoothstep(level + 0.02, level - 0.02, v_height) * step(0.001, filled);
	float line = exp(-pow((v_height - level) / 0.03, 2.0)) * step(0.001, filled) * (1.0 - step(0.999, filled));
	vec3 color = mix(deep_color.rgb, mix(body_color.rgb, rim_color.rgb, threads * 0.7), inside);
	color = mix(color, rim_color.rgb, clamp(edge * (0.55 + 0.45 * filled) + line, 0.0, 1.0));
	ALBEDO = mix(color, body_color.rgb, v_tail * 0.7);
	ALPHA = clamp(0.1 + edge * 0.95 + inside * 0.6 + line, 0.0, 0.95) * (1.0 - v_tail) * (1.0 - v_tail * 0.5);
}
