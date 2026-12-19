shader_type spatial;
// The cracks Celestial Rupture leaves in the ground: the edges of a jagged cell pattern, drawn as thin hot lines
// that spread out from the centre as progress runs 0..1, glow white-hot first and cool to the glow colour, and
// fade with fade. The skill's radius is at 0.95 of the plane's half size. game_time flickers the heat, so it
// holds on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.48, 0.1, 1.0);
uniform float cell_scale = 5.0;
uniform float crack_width = 0.045;
uniform float jag = 0.12;
uniform float seed = 0.0;
uniform float heat = 1.0;
uniform float intensity = 1.0;
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float game_time = 0.0;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float edge_distance(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g + seed);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	vec2 q = p + jag * vec2(sin(p.y * 9.0 + seed), cos(p.x * 9.0 + seed * 1.7));
	float crack = 1.0 - smoothstep(crack_width * 0.4, crack_width, edge_distance(q * cell_scale));
	float reach = progress * 1.05;
	float spread = 1.0 - smoothstep(reach - 0.12, reach, r);
	float edge_fall = 1.0 - smoothstep(0.55, 0.95, r + 0.15 * sin(atan(p.y, p.x) * 5.0 + seed));
	float flicker = 0.85 + 0.15 * sin(game_time * 7.0 + r * 12.0);
	float k = crack * spread * edge_fall * intensity * fade * flicker;
	float hot = clamp(heat * (1.0 - r), 0.0, 1.0);
	ALBEDO = mix(glow_color.rgb, core_color.rgb, hot) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
