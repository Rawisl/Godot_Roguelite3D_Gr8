shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The border of a reward card that raises a held skill to a higher tier: a bright line on the card's edge, a halo
// round it that swells and fades, and two lights that run round the edge (ui/screens/card_glow.gd). The rect is the
// card and a margin on every side.

uniform vec2 rect_size = vec2(396.0, 496.0);
uniform float margin = 28.0;
uniform float corner = 12.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
// 0..1 through the swell, and the way the running lights have gone, in rounds.
uniform float pulse : hint_range(0.0, 1.0) = 0.5;
uniform float turn = 0.0;
uniform float run_light : hint_range(0.0, 1.0) = 1.0;
uniform float line_width = 7.0;
uniform float inner_reach = 16.0;
uniform vec2 halo_strength = vec2(0.45, 0.95);
uniform float run_length = 5.0;

void fragment() {
	vec2 half_card = rect_size * 0.5 - vec2(margin);
	vec2 at = UV * rect_size - rect_size * 0.5;
	vec2 q = abs(at) - half_card + vec2(corner);
	// Pixels outside the card's edge, below zero inside it.
	float off = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float strength = mix(halo_strength.x, halo_strength.y, pulse);
	float outside = pow(clamp(1.0 - off / margin, 0.0, 1.0), 2.4);
	float inside = exp(min(off, 0.0) / inner_reach) * 0.6;
	float halo = (off > 0.0 ? outside : inside) * strength;
	float line = 1.0 - smoothstep(line_width * 0.35, line_width * 0.65, abs(off + line_width * 0.5));
	float round_way = atan(at.y / half_card.y, at.x / half_card.x) / TAU;
	// Each light has a long tail and a soft head.
	float along = fract(round_way * 2.0 - turn * 2.0);
	float light = pow(along, run_length) * smoothstep(1.0, 0.82, along) * 2.2 * run_light;
	float near = off > 0.0 ? outside : exp(off / (inner_reach * 0.5));
	vec3 core = mix(glow_color.rgb, vec3(1.0), 0.35 + 0.4 * pulse);
	vec3 rgb = glow_color.rgb * halo + core * line * mix(0.75, 1.0, pulse)
			+ mix(glow_color.rgb, vec3(1.0), 0.7) * light * near;
	// The line covers the frame under it; the halo mostly adds its light.
	COLOR = vec4(rgb, clamp(line + halo * 0.55 + light * near * 0.5, 0.0, 1.0)) * COLOR.a;
}
