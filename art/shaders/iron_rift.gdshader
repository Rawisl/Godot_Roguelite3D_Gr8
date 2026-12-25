shader_type spatial;
// Ground split by a blow of the Chained Dragon (AbyssRupture): a cleft with a lit and a dark wall, ragged lips and soot round
// them, embers that breathe at its bottom until they cool. UV.x is the second a place opens at, UV.y runs across it.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform vec4 ink_color : source_color = vec4(0.1, 0.05, 0.04, 1.0);
uniform vec4 wall_color : source_color = vec4(0.3, 0.25, 0.23, 1.0);
uniform float open_time = 0.07;
// Set by the script: seconds since the blow, seconds it glows, and the whole life.
uniform float age = 0.0;
uniform float smoulder = 1.0;
uniform float life = 1.5;

varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float since = age - UV.x;
	if (since < 0.0) {
		discard;
	}
	float opened = smoothstep(0.0, open_time, since);
	float rough = texture(noise_texture, ground * 0.33).r;
	float grain = texture(noise_texture, ground * 0.9).a;
	float side = (UV.y - 0.5) * 2.0;
	float off = abs(side + (rough - 0.5) * 0.55);
	float lips = mix(0.2, 0.52, rough) * opened;
	float inside = 1.0 - smoothstep(lips - 0.07, lips + 0.04, off + (grain - 0.5) * 0.12);
	float soot = (1.0 - smoothstep(lips, 1.0, off)) * (0.35 + 0.65 * grain) * 0.75;
	float heat = 1.0 - clamp(age / smoulder, 0.0, 1.0);
	// The far wall catches the light, the near one is dark.
	float wall = smoothstep(-lips, lips, side) * smoothstep(lips * 0.35, lips, off);
	vec3 cleft = mix(ink_color.rgb * 0.25, wall_color.rgb * (0.5 + 0.8 * grain), wall);
	float beat = 0.75 + 0.25 * sin(TIME * 5.0 + ground.x * 3.0 + ground.y * 2.0);
	float ember = (1.0 - smoothstep(0.0, lips * mix(0.45, 1.05, heat), off)) * smoothstep(1.0 - heat * 1.15, 1.35 - heat * 0.9, rough * 0.45 + grain * 0.55 + 0.2) * beat;
	cleft = mix(cleft, glow_color.rgb, clamp(ember * 1.3, 0.0, 1.0));
	cleft = mix(cleft, core_color.rgb, clamp(ember * heat * 1.6 - 0.7, 0.0, 1.0));
	vec3 around = ink_color.rgb * 0.6 + glow_color.rgb * heat * heat * 0.45 * (1.0 - smoothstep(lips, lips + 0.45, off));
	ALBEDO = mix(around, cleft, inside);
	ALPHA = max(inside, soot * opened) * clamp((life - age) / 0.5, 0.0, 1.0);
}
