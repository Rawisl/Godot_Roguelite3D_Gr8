shader_type spatial;
// Ring at the commander's feet. While the Fortress is under attack an arrow head grows out of it toward -Z; the
// script turns the mesh so that is the way to the Fortress. Depth test stays on, so walls and units hide it.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.05, 0.06, 0.08, 0.55);
// Sizes are in metres; the plane must hold radius + arrow_length on every side.
uniform float radius = 0.95;
uniform float width = 0.11;
uniform float rim_width = 0.03;
uniform float glow_falloff = 0.14;
uniform float glow_strength = 0.55;
uniform float arrow_length = 0.52;
uniform float arrow_half_width = 0.36;
// 0 no arrow, 1 the whole arrow.
uniform float arrow = 0.0;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float d = abs(length(local_xz) - radius) - width * 0.5;
	if (arrow > 0.01) {
		// Distance to a triangle standing on the ring with its tip outward.
		vec2 p = vec2(abs(local_xz.x), -local_xz.y - radius);
		vec2 tip = vec2(arrow_half_width, arrow_length) * arrow;
		float side = dot(p - vec2(tip.x, 0.0), normalize(vec2(tip.y, tip.x)));
		d = min(d, max(side, -p.y - width * 0.5));
	}
	float soft = max(fwidth(d), 0.001);
	float core = 1.0 - smoothstep(-soft, soft, d);
	float rim = 1.0 - smoothstep(-soft, soft, d - rim_width);
	float glow = exp(-max(d, 0.0) / glow_falloff) * glow_strength;
	ALBEDO = mix(mix(ring_color.rgb, rim_color.rgb, rim), ring_color.rgb, core);
	ALPHA = max(max(core * ring_color.a, rim * rim_color.a), glow * ring_color.a);
}
