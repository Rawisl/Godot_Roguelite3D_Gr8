shader_type spatial;
// A body of ghost fire: the fox of the Spirit Fox card and the souls of the Soul Snatcher. UV.y runs from the nose, 0, to the end of
// the tail, 1. The rim burns bright round a dark, clear middle, flames of passive_matter run back along it, and towards the tail it
// is torn into licks that sway.
render_mode unshaded, blend_mix, cull_back, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.05, 0.2, 0.6, 1.0);
uniform vec4 body_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.8, 0.96, 1.0, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform vec2 tile = vec2(2.0, 1.1);
uniform float flow = 0.9;
// Metres the end of the tail sways, how much of it is torn, and where along the body that starts.
uniform float sway = 0.12;
uniform float torn : hint_range(0.0, 1.0) = 0.85;
uniform float torn_from : hint_range(0.0, 1.0) = 0.5;
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
// 0 calm to 1 about to strike: brighter and hotter.
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float game_time = 0.0;

// Drawn from a PassiveBatch each piece adds its own: INSTANCE_CUSTOM y to seed, z the bend of the body along its turn (one over the
// radius, in its own size).
varying float v_seed;

void vertex() {
	v_seed = seed + INSTANCE_CUSTOM.y;
	float back = smoothstep(torn_from * 0.6, 1.0, UV.y);
	VERTEX.x += INSTANCE_CUSTOM.z * VERTEX.z * VERTEX.z * 0.5;
	VERTEX.x += sin(UV.y * 7.0 - game_time * 7.0 + v_seed) * sway * back;
	VERTEX.y += cos(UV.y * 6.0 - game_time * 5.0 + v_seed) * sway * 0.5 * back;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.7);
	float lick = texture(matter, UV * tile + vec2(v_seed, -game_time * flow)).r;
	float fine = texture(matter, UV * tile * 2.3 + vec2(v_seed + 0.4, -game_time * flow * 1.6)).r;
	float fire = lick * 0.65 + fine * 0.35;
	float back = smoothstep(torn_from, 1.0, UV.y) * torn;
	if (fire < back) {
		discard;
	}
	float ember = 1.0 - smoothstep(0.0, 0.16, fire - back);
	vec3 color = mix(core_color.rgb, body_color.rgb, clamp(edge * 1.2 + fire * 0.55 + heat * 0.25, 0.0, 1.0));
	color = mix(color, rim_color.rgb, clamp(edge * edge * 1.2 + ember * step(0.01, back) + heat * fire * 0.5, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(opacity * (0.5 + 0.6 * edge + 0.35 * fire + 0.2 * heat), 0.0, 1.0);
}
