shader_type spatial;
// White screen of an impact frame: a quad drawn over the whole view from any camera, on top of
// the world, with black ink rays bursting out from one point on screen:
// - a white centre with a ring of sharp black spikes round it
// - thick rays of different lengths tapering to needle points, the ink of the burst
// - thin grey speed lines between them
// The shapes that stay on screen draw over it in skill_impact_silhouette, whose render priority
// is higher than this material's. SkillAreaFx sets burst_center, inner_radius, grow and fade.
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, blend_mix;

uniform vec4 screen_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Where the rays start, in screen UV, and the radius they start from, in screen heights.
uniform vec2 burst_center = vec2(0.5, 0.5);
uniform float inner_radius = 0.05;
// 0 to 1 over the frame: how far the rays have shot out.
uniform float grow = 1.0;
// Longest ray in screen heights, and the shortest as a part of it.
uniform float ray_reach = 1.1;
uniform float ray_short = 0.2;
// Rays round the circle at three sizes: the more, the thinner each.
uniform float ray_count_wide = 23.0;
uniform float ray_count = 61.0;
uniform float ray_count_fine = 157.0;
// Higher is fewer, thinner rays; taper narrows a ray towards its tip.
uniform float ray_threshold = 0.55;
uniform float ray_taper = 0.55;
// Softness of the ray edges: lower is sharper.
uniform float ray_soft = 0.01;
// Spike ring: the white centre is centre_hole of inner_radius wide; spikes start there and the
// longest reach star_reach times inner_radius further; star_count spikes round the circle,
// star_sharp makes them thinner and more pointed.
uniform float centre_hole = 0.45;
uniform float star_reach = 1.6;
uniform float star_count = 34.0;
uniform float star_sharp = 3.0;
uniform float speed_line_alpha = 0.35;
uniform float seed = 0.0;
uniform float fade = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

// Smooth noise round the circle: x in [0, 1) turned freq times, wrapping without a seam.
float ring_noise(float x, float freq) {
	float p = x * freq;
	float i = floor(p);
	float f = fract(p);
	float a = hash(mod(i, freq));
	float b = hash(mod(i + 1.0, freq));
	return mix(a, b, f * f * (3.0 - 2.0 * f));
}

void vertex() {
	// The quad mesh is 1 x 1: its corners land on the corners of the view.
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

void fragment() {
	vec2 d = SCREEN_UV - burst_center;
	d.x *= VIEWPORT_SIZE.x / max(VIEWPORT_SIZE.y, 1.0);
	float r = length(d);
	float a = atan(d.y, d.x) / 6.2831853 + 0.5;
	float hole = inner_radius * centre_hole;
	float out_r = r - hole;
	// Each direction has its own reach; the rays shoot out with grow.
	float reach = ray_reach * mix(ray_short, 1.0, ring_noise(a, ray_count_wide)) * grow;
	float along = out_r / max(reach, 0.0001);
	float inside = step(0.0, out_r) * step(along, 1.0);
	float body = ring_noise(a, ray_count) * 0.7 + ring_noise(a, ray_count_fine) * 0.4;
	float edge = ray_threshold + clamp(along, 0.0, 1.0) * ray_taper;
	float ink = smoothstep(edge, edge + ray_soft, body) * inside;
	// Spikes round the white centre: each direction reaches out by a sharpened noise, and the
	// spike narrows to a point towards its tip.
	float spike_len = inner_radius * (0.35 + star_reach * pow(ring_noise(a, star_count), star_sharp)) * grow;
	float spike_u = out_r / max(spike_len, 0.0001);
	float spike_body = ring_noise(a, star_count * 3.0);
	float star = step(0.0, out_r) * step(spike_u, 1.0)
		* smoothstep(spike_u * 0.9 - 0.05, spike_u * 0.9 - 0.05 + ray_soft * 2.0, spike_body);
	ink = max(ink, star);
	float lines = smoothstep(0.82, 0.86, ring_noise(a, ray_count_fine * 2.0)) * speed_line_alpha
		* step(0.0, out_r) * step(out_r, ray_reach * grow * 1.2);
	float dark = max(ink, lines);
	ALBEDO = mix(screen_color.rgb, ink_color.rgb, dark);
	ALPHA = screen_color.a * fade;
}
