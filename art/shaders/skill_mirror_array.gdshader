shader_type spatial;
// The mirrors of Mirror Array, drawn as one MultiMesh of upright quads (INSTANCE_CUSTOM.x is how far the mirror
// has risen, y the flash of a bounce on the glass, z how far it has broken, w a seed; the instance colour's r is
// how far it has cracked and g how charged it is). A line of light stands first, then the mirror forms from the
// foot up: a pointed crystal shape with a double metal frame and a see-through glass that fakes a reflection (no
// scene capture), each mirror a little different in tint, with rune rings turning slowly inside. A bounce flashes
// a four pointed star and a ripple from the middle; cracks run from the middle to the frame as it overloads.
// `fade` dims the whole mirror, `flicker` 0 (Reduce flashing) lowers the flash.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 frame_color : source_color = vec4(0.84, 0.86, 0.92, 1.0);
uniform vec4 glass_high_color : source_color = vec4(0.62, 0.78, 1.0, 1.0);
uniform vec4 glass_low_color : source_color = vec4(0.3, 0.18, 0.55, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Size of the quad in metres and the width of the frame.
uniform vec2 size_m = vec2(1.0, 1.6);
uniform float frame_m = 0.07;
// How deep the points at the top and the foot are cut.
uniform float point_m = 0.24;
uniform float glass_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying vec4 v_custom;
varying vec4 v_state;
varying vec2 v_local;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_state = COLOR;
	v_local = VERTEX.xy;
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float rise = v_custom.x;
	float flash = v_custom.y;
	float broken = v_custom.z;
	float seed = v_custom.w;
	float crack = v_state.r;
	float charge = v_state.g;
	float up = clamp(v_local.y / size_m.y, 0.0, 1.0);
	float x = v_local.x;
	// Distance to the edge of the pointed shape: the sides, and the two slopes at each end.
	float half_w = size_m.x * 0.5;
	float near_end = min(v_local.y, size_m.y - v_local.y);
	float slope = (near_end - point_m * abs(x) / half_w) * 0.9;
	float edge = min(half_w - abs(x), slope);
	if (edge < 0.0) {
		discard;
	}
	vec3 col;
	float alpha;
	float forming = clamp((rise - 0.3) / 0.7, 0.0, 1.0);
	if (up > forming) {
		// Not formed here yet: only the line of light standing up.
		if (abs(x) > 0.025 || up > rise / 0.3 || rise <= 0.0) {
			discard;
		}
		col = core_color.rgb;
		alpha = 0.9;
	} else {
		float frame = 1.0 - smoothstep(frame_m * 0.8, frame_m, edge);
		float inner_line = 1.0 - smoothstep(0.008, 0.016, abs(edge - frame_m * 1.8));
		float across = x / size_m.x + 0.5;
		float d = (across + up * 0.7) - (0.55 + 0.12 * sin(seed * 6.2832)) - 0.06 * sin(game_time * 1.3 + seed * 9.0);
		float sheen = exp(-d * d * 36.0) * 0.45 + exp(-(d - 0.3) * (d - 0.3) * 260.0) * 0.3;
		vec3 tint = mix(glass_high_color.rgb, vec3(0.82, 0.62, 1.0), fract(seed * 2.3));
		vec3 glass = mix(glass_low_color.rgb, tint, up) + core_color.rgb * sheen;
		// Rune rings turning inside the glass, faster as it charges and cracks.
		vec2 p = vec2(x, v_local.y - size_m.y * 0.5);
		float r = length(p);
		float a = atan(p.y, p.x + 0.00001);
		float turn = game_time * (0.5 + 2.5 * crack) + seed * 6.0;
		float cell = fract((a + turn * sign(seed - 0.45)) / TAU * 9.0);
		float runes = step(abs(r - 0.3), 0.035) * step(0.3, cell) * step(cell, 0.65);
		float rings = (1.0 - smoothstep(0.006, 0.014, abs(r - 0.22))) + (1.0 - smoothstep(0.006, 0.014, abs(r - 0.38)));
		float marks = clamp(runes + rings, 0.0, 1.0) * (0.3 + 0.7 * charge);
		glass = mix(glass, core_color.rgb, marks * 0.7 + charge * exp(-r * r * 60.0));
		col = mix(glass, frame_color.rgb, frame);
		col = mix(col, core_color.rgb, inner_line * 0.6);
		// A bounce: a four pointed star and a ripple running out from the middle.
		float star = max(exp(-abs(p.x) * 45.0) * exp(-abs(p.y) * 6.0), exp(-abs(p.y) * 45.0) * exp(-abs(p.x) * 8.0));
		float ripple = exp(-pow((r - (1.0 - flash) * 0.55) / 0.03, 2.0)) * step(0.001, flash);
		col += core_color.rgb * (star * 1.5 + ripple * 0.8) * flash * mix(0.5, 1.0, flicker);
		// Cracks from the middle out to the frame.
		float ray = fract((a + PI) / TAU * 7.0 + 0.12 * sin(r * 23.0 + floor((a + PI) / TAU * 7.0) * 3.0));
		float split = (1.0 - smoothstep(0.006, 0.016, abs(ray - 0.5) * r))
				* step(r, crack * (0.55 + 0.35 * hash(floor((a + PI) / TAU * 7.0) + seed * 30.0)));
		col = mix(col, core_color.rgb, split);
		// The last moment before it breaks, and breaking.
		col += core_color.rgb * smoothstep(0.85, 1.0, crack) * 0.3 * mix(0.4, 1.0, flicker);
		col = mix(col, core_color.rgb, broken * mix(0.4, 0.8, flicker));
		alpha = clamp(mix(glass_alpha, 1.0, max(frame, max(split, marks * 0.6))) + flash * 0.25, 0.0, 1.0);
	}
	ALBEDO = col;
	ALPHA = alpha * (1.0 - broken) * fade;
}
