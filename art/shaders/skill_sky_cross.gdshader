shader_type spatial;
// One arch of the high tier Sky Blade's glowing X, on an upright plane standing on one of the cuts
// the blades left in the floor (local X along the cut, local Y up, metres, y = 0 on the floor). The
// arch bows up over the cut, its top curving down to the cut's two ends, and grows from the cut to
// `height` as rise goes from 0 to 1. The light is densest right on the cut: a white core along the
// floor in a rim-coloured glow; higher up the arch is only a soft haze in the darker palette
// colours, broken into streaks that drift up, with small diamond shards rising through it. fade
// takes the whole arch away. SkillFxManager sets the colours from the sword's palette, the size and
// the timing.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 core_color : source_color = vec4(0.957, 0.965, 0.973, 1.0);
uniform vec4 rim_color : source_color = vec4(0.788, 0.82, 0.851, 1.0);
uniform vec4 band_color : source_color = vec4(0.541, 0.592, 0.651, 1.0);
uniform vec4 shard_color : source_color = vec4(0.706, 0.745, 0.788, 1.0);
uniform vec4 mid_color : source_color = vec4(0.357, 0.4, 0.451, 1.0);
uniform vec4 tail_color : source_color = vec4(0.18, 0.204, 0.235, 1.0);

// Half the cut's length and the arch's full height, in metres; how round the arch is (1 a parabola,
// lower flatter on top).
uniform float half_length = 3.75;
uniform float height = 3.0;
uniform float roundness = 0.7;
// The core on the cut: metres it reaches up, and how bright it is over 1 (bloom).
uniform float core_height = 0.12;
uniform float intensity = 1.8;
// The glow just above the core: metres it falls off over, and its strength.
uniform float glow_height = 0.5;
uniform float glow_strength = 0.9;
// The haze filling the arch: its strength, how fast it thins out upwards, the share of the height
// at the top that blurs away, and how many streaks across the arch and how fast they rise.
uniform float haze_alpha = 0.55;
uniform float haze_falloff = 1.6;
uniform float top_blur = 0.45;
uniform float streaks = 9.0;
uniform float streak_speed = 1.2;
// Shards: cells per metre, the share of cells holding one, their size in metres, and how fast they
// rise in metres per second.
uniform float shard_density = 1.5;
uniform float shard_chance = 0.3;
uniform float shard_size = 0.1;
uniform float shard_rise = 1.5;
// Timing, set per frame.
uniform float rise = 1.0;
uniform float fade = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;
uniform float seed = 0.0;

varying vec2 local_xy;

float hash(vec2 p) {
	return fract(sin(dot(p + seed, vec2(127.1, 311.7))) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	float a = hash(vec2(i, 3.7));
	float b = hash(vec2(i + 1.0, 3.7));
	return mix(a, b, f * f * (3.0 - 2.0 * f));
}

// Layer src (premultiplied) over dst.
vec4 over(vec4 src, vec4 dst) {
	return src + dst * (1.0 - src.a);
}

void vertex() {
	local_xy = VERTEX.xy;
}

void fragment() {
	float u = local_xy.x / max(half_length, 0.001);
	float y = max(local_xy.y, 0.0);
	float inside = max(1.0 - u * u, 0.0);
	// The arch: highest over the middle of the cut, down to the floor at its ends.
	float top = height * rise * pow(inside, roundness);
	float v = y / max(top, 0.001);
	// The ends of the cut thin out like the cut itself.
	float along = pow(inside, 0.5);
	// White core lying on the cut.
	float core = exp(-y / max(core_height, 0.001)) * along;
	float white = exp(-y / max(core_height * 0.4, 0.001)) * along;
	vec3 core_rgb = mix(rim_color.rgb, core_color.rgb * intensity, clamp(white, 0.0, 1.0));
	// Glow just above it.
	float glow = exp(-y / max(glow_height, 0.001)) * glow_strength * along;
	// Haze filling the arch, thinning upwards and blurred away at the top.
	float streak = mix(0.45, 1.0, smoothstep(0.25, 0.85,
			noise1(u * streaks + noise1(y * 1.3 - game_time * streak_speed) * 1.5)));
	float body = pow(clamp(1.0 - v, 0.0, 1.0), haze_falloff);
	float soft_top = 1.0 - smoothstep(1.0 - top_blur, 1.0, v);
	float haze = body * soft_top * streak * haze_alpha * along * step(0.0, local_xy.y);
	vec3 haze_rgb = mix(band_color.rgb, mix(mid_color.rgb, tail_color.rgb, clamp(v * 1.4 - 0.4, 0.0, 1.0)),
			clamp(v * 1.5, 0.0, 1.0));
	vec4 acc = vec4(haze_rgb * haze, haze);
	// The glow adds light: little alpha for its colour.
	acc = over(vec4(rim_color.rgb * glow, glow * 0.35), acc);
	acc = over(vec4(core_rgb * clamp(core, 0.0, 1.0), clamp(core, 0.0, 1.0)), acc);
	// Diamond shards rising inside the arch.
	vec2 p = vec2(local_xy.x, y - game_time * shard_rise);
	vec2 cell = floor(p * shard_density);
	vec2 jitter = vec2(hash(cell), hash(cell + 17.0));
	vec2 q = p - (cell + 0.2 + jitter * 0.6) / shard_density;
	float turn = hash(cell + 5.0) * 6.2832;
	q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	float diamond = abs(q.x) * 2.5 + abs(q.y);
	float has = step(1.0 - shard_chance, hash(cell + 9.0));
	float shard = (1.0 - smoothstep(shard_size * 0.8, shard_size, diamond)) * has
			* (1.0 - smoothstep(0.7, 1.0, v)) * along;
	acc = over(vec4(shard_color.rgb * intensity * shard, shard), acc);
	acc *= fade * flicker;
	ALBEDO = acc.rgb;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
