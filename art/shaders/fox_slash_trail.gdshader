shader_type spatial;
// Sword-slash mark of the Fox Commander combo: a flat crescent of sword energy on the sword's hit area,
// drawn like the Sword Wave (skill_sword_wave.gdshader). fox_slash_trails.gd builds the band: UV.x runs
// along the cut (0 where the swing starts, 1 where it ends), UV.y is metres in from the outer edge toward
// the fox (negative past it, up to band_depth), UV2.x is the clip frame the blade passed that point, over 100.
// - Body: thick in the middle of the cut and pointed at both ends (a crescent), strongest at the outer edge
//   and fading in toward the fox over body_depth; past that a faint soft tail (tail_alpha) runs on to
//   band_depth and blurs out.
// - Rim: a bright edge along the outer edge, white in the middle of the cut.
// - Glow: a soft haze just past the edge, and a hot spot where the blade is right now.
// - Ragged core: a thick bright core along the edge, core_depth metres in at the middle of the cut,
//   whose inner side is torn into strands by streaks of noise running along the cut; the same
//   streaks eat the body behind it (ragged 0 turns the tearing off, core_alpha 0 the core).
// - Shell: a faint, wider ring shell_gap metres past the edge, shell_width wide, that fades out sooner
//   than the body (shell_alpha 0 turns it off). fox_slash_trails.gd builds the band out to reach it.
// The clip drives `trail_time` (current clip frame): each point lights up as the blade passes it and fades
// over `life` frames down to linger * linger_floor; fox_slash_trails.gd holds linger at 1 through the swing
// and then brings it to 0 over the mark's fade time.
// `opacity` is set by fox_slash_trails.gd: 0 hides the mark when reduced flashing is on or a skill plays.
// Premultiplied alpha lets the body blend normally while the glow only adds light.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform float trail_time = -1000.0;
uniform float frame_from = 0.0;
uniform float frame_to = 10.0;
// Frames each point of the mark takes to fade back to the light one that stays.
uniform float life = 4.0;
uniform float opacity = 1.0;
// 1 through the swing, fading to 0 once the blade has passed the end (set per ribbon by the script).
uniform float linger = 0.0;
uniform float linger_floor : hint_range(0.0, 1.0) = 0.35;

// Same Frost palette as the Sword Wave (art/palette.md, Skill chỉ huy).
uniform vec4 core_color : source_color = vec4(0.914, 0.988, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.663, 0.914, 0.969, 1.0);
uniform vec4 band_color : source_color = vec4(0.161, 0.725, 0.910, 1.0);
uniform vec4 shard_color : source_color = vec4(0.522, 0.859, 0.949, 1.0);
uniform vec4 mid_color : source_color = vec4(0.141, 0.475, 0.616, 1.0);
uniform vec4 tail_color : source_color = vec4(0.090, 0.224, 0.306, 1.0);

// Metres of band in from the tip's path, and of glow past it (fox_slash_trails.gd builds the band to match).
uniform float band_depth = 0.95;
// Metres of the bright body in from the edge; the rest of band_depth is the soft tail, at most tail_alpha.
uniform float body_depth = 0.95;
uniform float tail_alpha = 0.35;
uniform float glow_margin = 0.15;
// How sharply the band thins to a point at each end of the cut (higher is thinner ends).
uniform float tip_power = 0.7;
uniform float trail_falloff = 1.2;
uniform float body_back = 0.2;
uniform float body_front = 0.8;
// Rim and glow widths in metres; head_width is how much of the cut (0..1 round its middle) has a white rim.
uniform float rim_width = 0.11;
uniform float glow_width = 0.12;
uniform float glow_alpha = 0.8;
uniform float head_width = 0.5;
// How many frames the hot spot of the blade spreads over, and how soft the opening edge is in frames.
uniform float spot_frames = 0.6;
uniform float reveal_soft = 0.3;
// The Compatibility renderer has no HDR, so a high brightness burns to white.
uniform float brightness = 2.0;

// How much of the body the streaks eat (0 none, 1 down to the edge), how many streaks lie across the
// band and how long they run along the cut, and how soft their edges are.
uniform float ragged : hint_range(0.0, 1.0) = 0.75;
uniform float streak_count = 9.0;
uniform float streak_length = 2.5;
uniform float ragged_soft = 0.08;
// Metres of bright core in from the edge at the middle of the cut, and how strong it is.
uniform float core_depth = 0.5;
uniform float core_alpha = 0.95;
// The outer shell: metres past the edge it starts, its width, its strongest alpha, how pointed its
// ends are, and how much faster than the body it fades (2 is twice as fast).
uniform float shell_gap = 0.12;
uniform float shell_width = 0.22;
uniform float shell_alpha = 0.35;
uniform float shell_tip_power = 0.35;
uniform float shell_fade_speed = 2.0;

varying vec2 band;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
varying float at_frame;

void vertex() {
	band = UV;
	at_frame = UV2.x * 100.0;
}

void fragment() {
	float started = step(frame_from - 0.001, trail_time);
	float swinging = started * (1.0 - step(frame_to, trail_time));
	// The blade has passed this point, and how long ago.
	float reached = 1.0 - smoothstep(trail_time, trail_time + max(reveal_soft, 0.001), at_frame);
	float age = max(trail_time - at_frame, 0.0);
	float live = pow(clamp(1.0 - age / max(life, 0.001), 0.0, 1.0), 1.4);
	float fade = max(live, linger * linger_floor) * started * reached;

	float a = clamp(band.x, 0.0, 1.0);
	float taper = pow(clamp(sin(3.14159265 * a), 0.0, 1.0), tip_power);
	float depth = band_depth * taper;
	float behind = band.y;
	float aa = max(fwidth(behind), 1e-4) * 1.5;

	float along = 1.0 - clamp(behind / max(body_depth * taper, 0.001), 0.0, 1.0);
	float tail = 1.0 - clamp(behind / max(depth, 0.001), 0.0, 1.0);
	float in_trail = smoothstep(-aa, 0.0, behind) * step(behind, depth);
	// The bright body, and under it the soft tail running on to band_depth and fading out toward the fox.
	float body_k = pow(along, trail_falloff) * mix(body_back, body_front, along);
	body_k = max(body_k, tail_alpha * tail * tail * (3.0 - 2.0 * tail)) * in_trail;
	// Torn strands: noise stretched along the cut, so each streak keeps going round the arc; the body
	// stays only where it is stronger (nearer the edge) than the streak there.
	float across = behind / max(depth, 0.001);
	vec2 sp = vec2(a * streak_length, across * streak_count);
	float streak = value_noise(sp) * 0.7 + value_noise(sp * vec2(2.3, 2.1) + 7.3) * 0.3;
	float keep = smoothstep(streak * ragged - ragged_soft, streak * ragged + ragged_soft, along);
	body_k *= mix(1.0, keep, step(0.0, behind));
	// The core reaches in to core_depth less what the streak there tears off.
	float core_reach = core_depth * taper * (1.0 - ragged * streak);
	float core_k = (1.0 - smoothstep(core_reach - ragged_soft, core_reach + ragged_soft, behind))
		* smoothstep(-aa, 0.0, behind) * core_alpha * step(0.001, taper);
	// White right at the edge, the rim's colour where the strands end.
	vec3 core_rgb = mix(rim_color.rgb, core_color.rgb, clamp(1.0 - behind / max(core_reach, 0.001), 0.0, 1.0));
	vec3 body_rgb = mix(mix(tail_color.rgb, mid_color.rgb, along), mix(band_color.rgb, shard_color.rgb, along), along);

	float rw = rim_width * taper;
	float rim_k = exp(-abs(behind) / max(rw, 0.001)) * smoothstep(-rw * 2.0, 0.0, behind) * step(0.001, taper);
	float head = 1.0 - smoothstep(0.0, max(head_width, 0.001), abs(a - 0.5) * 2.0);
	vec3 rim_rgb = mix(rim_color.rgb, core_color.rgb, head);

	float glow_k = exp(-max(-behind, 0.0) / max(glow_width, 0.001)) * step(behind, 0.0)
		* (1.0 - smoothstep(glow_margin * 0.6, glow_margin, -behind)) * glow_alpha * taper * 0.5;
	// The hot spot of the cut, on the tip's path where the blade is now.
	float hot = exp(-abs(trail_time - at_frame) / max(spot_frames, 0.001)) * exp(-abs(behind) / max(rw * 2.5, 0.001))
		* swinging * step(0.001, taper);

	// The outer shell, past the glow, fading out sooner than the body.
	float shell_mid = -(shell_gap + shell_width * 0.5);
	float shell_k = 1.0 - smoothstep(0.0, shell_width * 0.5, abs(behind - shell_mid));
	shell_k *= pow(clamp(sin(3.14159265 * a), 0.0, 1.0), shell_tip_power) * shell_alpha;
	// Brighter on its inner side, toward the slash.
	shell_k *= mix(0.55, 1.0, clamp((behind - (shell_mid - shell_width * 0.5)) / max(shell_width, 0.001), 0.0, 1.0));
	float shell_fade = pow(max(live, linger * linger_floor), shell_fade_speed) * started * reached;

	vec4 acc = vec4(body_rgb * body_k, body_k);
	float shell_a = clamp(shell_k * shell_fade / max(fade, 0.001), 0.0, 1.0);
	acc = vec4(rim_color.rgb * shell_a, shell_a * 0.6) + acc * (1.0 - shell_a);
	acc = vec4(band_color.rgb * glow_k, glow_k) + acc * (1.0 - glow_k);
	core_k = clamp(core_k, 0.0, 1.0);
	acc = vec4(core_rgb * core_k, core_k) + acc * (1.0 - core_k);
	rim_k = clamp(rim_k, 0.0, 1.0);
	acc = vec4(rim_rgb * rim_k, rim_k) + acc * (1.0 - rim_k);
	hot = clamp(hot, 0.0, 1.0);
	acc = vec4(core_color.rgb * hot, hot) + acc * (1.0 - hot);
	acc *= fade * opacity;
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
