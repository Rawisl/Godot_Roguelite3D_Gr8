shader_type spatial;
// Energy ribbon of the Arcane Singularity: a long band spiralling in towards the core, built by
// SingularityFx (UV.x runs from the outer end, 0, to the end at the core, 1; UV.y across the band).
// Bright streaks flow in along it, the band is drawn out from its outer end by grow, and wind twists
// it, more near the core, so it stretches and coils as it is pulled in.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 head_color : source_color = vec4(1.0, 0.7, 1.0, 1.0);
uniform vec4 tail_color : source_color = vec4(0.45, 0.12, 0.95, 1.0);
uniform float streaks = 3.0;
// 1 draws the whole band; 0 none of it.
uniform float grow = 1.0;
// Turns added to the band, in radians, and the way they go.
uniform float wind = 0.0;
uniform float direction = 1.0;
// Flow of the streaks: game time times their speed.
uniform float flow = 0.0;
uniform float brightness = 1.7;
uniform float fade = 1.0;

varying vec2 st;

void vertex() {
	float a = wind * direction * (0.3 + UV.x);
	float cs = cos(a);
	float sn = sin(a);
	VERTEX.xz = vec2(cs * VERTEX.x - sn * VERTEX.z, sn * VERTEX.x + cs * VERTEX.z);
	st = UV;
}

void fragment() {
	float s = st.x;
	float across = abs(st.y * 2.0 - 1.0);
	float body = 1.0 - smoothstep(0.3, 1.0, across);
	float line = 1.0 - smoothstep(0.0, 0.3, across);
	float visible = 1.0 - smoothstep(grow - 0.08, grow, s);
	float d = fract(s * streaks - flow);
	float lit = pow(max(d, 0.0001), 3.0) * (1.0 - smoothstep(0.93, 1.0, d));
	float ends = smoothstep(0.0, 0.1, s);
	float strength = (0.22 + 1.1 * lit) * body + line * 0.4;
	vec3 col = mix(tail_color.rgb, head_color.rgb, clamp(s * 0.7 + lit * 0.7, 0.0, 1.0));
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * strength * visible * ends * brightness * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
