shader_type spatial;
// Sword-slash mark of the Fox Commander combo: one flat crescent of sword energy in front of the fox, drawn
// like the Sword Wave (skill_sword_wave.gdshader), tilted along the way the sword cuts (fox_slash_trails.gd sets
// the tilt, size and place of each plane). It does not follow the sword.
// - Body: the trail behind the blade edge, lightest and strongest at the edge, darker and fainter behind it.
// - Rim: a bright edge along the blade, white in the middle.
// - Glow: a soft haze just in front of the blade, and a hot spot where the cut is right now.
// The clip drives `trail_time` (current clip frame): the crescent is swept open from one tip to the other
// between frame_from and frame_to (the frames the blade passed in the Blender sweep), then fades over `life`
// frames to a light mark that stays (linger) until fox_slash_trails.gd fades it for the next hit.
// `opacity` is set by fox_slash_trails.gd: 0 hides the mark when reduced flashing is on or a skill plays.
// Local -Z is the way the crescent opens; the node sits on the middle of its front edge.
// Premultiplied alpha lets the body blend normally while the glow only adds light.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform float trail_time = -1000.0;
uniform float frame_from = 0.0;
uniform float frame_to = 10.0;
// 1 sweeps the crescent open from its left tip to its right tip, -1 the other way.
uniform float sweep_flip = 1.0;
// Frames the mark takes to fade back to the light one that stays.
uniform float life = 4.0;
uniform float opacity = 1.0;
// 1 while the light mark stays, fading to 0 when the next hit comes (set per ribbon by the script).
uniform float linger = 0.0;
uniform float linger_floor : hint_range(0.0, 1.0) = 0.35;

// Same Frost palette as the Sword Wave (art/palette.md, Skill chỉ huy).
uniform vec4 core_color : source_color = vec4(0.914, 0.988, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.663, 0.914, 0.969, 1.0);
uniform vec4 band_color : source_color = vec4(0.161, 0.725, 0.910, 1.0);
uniform vec4 shard_color : source_color = vec4(0.522, 0.859, 0.949, 1.0);
uniform vec4 mid_color : source_color = vec4(0.141, 0.475, 0.616, 1.0);
uniform vec4 tail_color : source_color = vec4(0.090, 0.224, 0.306, 1.0);

// The crescent in wave space (see skill_sword_wave.gdshader): the radius of the front arc, the height of its
// centre, half the width of the arc, and the length and fall-off of the trail behind it.
uniform float arc_radius = 1.0;
uniform float arc_origin = -0.6;
uniform float arc_half = 0.85;
uniform float trail_length = 2.2;
uniform float trail_falloff = 1.2;
uniform float body_back = 0.2;
uniform float body_front = 0.8;
uniform float tip_power = 1.4;
uniform float side_soft = 0.3;
uniform float rim_width = 0.09;
uniform float glow_width = 0.12;
uniform float glow_alpha = 0.8;
uniform float head_width = 0.5;
// How wide the hot spot of the cut is, along the crescent (0..1), and the overall brightness. The
// Compatibility renderer has no HDR, so a high brightness burns to white.
uniform float spot_width = 0.18;
uniform float brightness = 2.0;
// Half the width of the crescent, tip to tip, in metres: the plane is sized to match.
uniform float half_width = 1.2;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float swing = clamp((trail_time - frame_from) / max(frame_to - frame_from, 0.001), 0.0, 1.0);
	float started = step(frame_from - 0.001, trail_time);
	float age = max(trail_time - frame_to, 0.0);
	float live = pow(clamp(1.0 - age / max(life, 0.001), 0.0, 1.0), 1.4);
	float fade = max(live, linger * linger_floor) * started;

	float s = max(half_width, 0.001) / arc_half;
	vec2 q = vec2(local_xz.x, -local_xz.y) / s;
	q.y += arc_origin + arc_radius;
	float aa = max(fwidth(q.y), 1e-4) * 1.5;

	vec2 o = vec2(0.0, arc_origin);
	float d_o = length(q - o);
	float xn = clamp(abs(q.x) / arc_half, 0.0, 1.0);
	float taper = sqrt(clamp(1.0 - xn * xn, 0.0, 1.0));
	float behind = arc_radius - d_o;
	float in_side = (1.0 - smoothstep(1.0 - side_soft, 1.0, xn)) * step(arc_origin, q.y);

	// How far along the swing this point is (0 at one tip, 1 at the other) and whether the blade has got there.
	float across = clamp(0.5 + 0.5 * sweep_flip * q.x / arc_half, 0.0, 1.0);
	float reached = 1.0 - smoothstep(swing - 0.001, swing + 0.1, across);
	// The blade is at `across == swing` while the swing runs.
	float at_blade = exp(-abs(across - swing) / max(spot_width, 0.001)) * (1.0 - step(0.999, swing));

	float len = trail_length * pow(taper, tip_power);
	float along = 1.0 - clamp(behind / max(len, 0.001), 0.0, 1.0);
	float in_trail = smoothstep(-aa, 0.0, behind) * step(behind, len) * in_side;
	float strength = pow(along, trail_falloff) * in_trail * reached;
	float body_k = strength * mix(body_back, body_front, along);
	vec3 body_rgb = mix(mix(tail_color.rgb, mid_color.rgb, along), mix(band_color.rgb, shard_color.rgb, along), along);

	float rw = rim_width * taper;
	float rim_k = exp(-abs(behind) / max(rw, 0.001)) * smoothstep(-rw * 2.0, 0.0, behind) * in_side * reached;
	float head = 1.0 - smoothstep(0.0, max(head_width, 0.001), xn);
	vec3 rim_rgb = mix(rim_color.rgb, core_color.rgb, head);

	float glow_k = exp(-max(-behind, 0.0) / max(glow_width, 0.001)) * step(behind, 0.0) * step(arc_origin, q.y)
		* glow_alpha * taper * reached * 0.5;
	// The hot spot of the cut, on the blade edge where the swing is now.
	float hot = at_blade * exp(-abs(behind) / max(rw * 2.5, 0.001)) * in_side;

	vec4 acc = vec4(body_rgb * body_k, body_k);
	acc = vec4(band_color.rgb * glow_k, glow_k) + acc * (1.0 - glow_k);
	rim_k = clamp(rim_k, 0.0, 1.0);
	acc = vec4(rim_rgb * rim_k, rim_k) + acc * (1.0 - rim_k);
	hot = clamp(hot, 0.0, 1.0);
	acc = vec4(core_color.rgb * hot, hot) + acc * (1.0 - hot);
	acc *= fade * opacity;
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
