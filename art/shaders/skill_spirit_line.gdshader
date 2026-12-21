shader_type spatial;
// The taut ribbon of Spirit Line: one upright quad whose local X runs from the fox's post (UV.x 0) to the far
// post (UV.x 1) and whose local Y is its height; the effect scales it to the distance between the posts. A
// white-blue core runs along its middle between two thin wavy layers of energy, violet on the outside, and
// waves of light run along it from the fox's post to the other. `grow` is how far it has been drawn from the
// fox's post, `echo` (0 to 1, -1 none) a pulse running back once it has joined, `bulge_at` and `bulge` swell it
// where an enemy touched it, `crack` is the gap that opens from its middle toward the posts when it breaks, and
// `fade` dims everything. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.55, 0.38, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
// Length of the ribbon in metres, so the pattern keeps its size however far apart the posts are.
uniform float length_m = 8.0;
// Waves a metre along the ribbon and the metres a second they run towards the far post.
uniform float wave_density = 0.45;
uniform float wave_speed = 1.8;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float echo = -1.0;
uniform float bulge_at = 0.5;
uniform float bulge : hint_range(0.0, 1.0) = 0.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the light shimmer, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

void fragment() {
	float x = UV.x;
	float y = UV.y * 2.0 - 1.0;
	float metres = x * length_m;
	float swell = bulge * exp(-pow((x - bulge_at) * length_m / 0.4, 2.0));
	float wave = pow(max(sin((metres * wave_density - game_time * wave_speed) * TAU), 0.0), 8.0);
	float core = 1.0 - smoothstep(0.06, 0.16 + 0.2 * swell + 0.06 * wave, abs(y));
	float glow = pow(max(1.0 - abs(y), 0.0), 2.4) * (0.4 + 0.45 * wave + 0.8 * swell);
	// The two outer layers weave against each other.
	float sway = sin(metres * 2.6 - game_time * 7.0 * flicker) * 0.14;
	float upper = 1.0 - smoothstep(0.02, 0.09, abs(y - 0.52 - sway));
	float lower = 1.0 - smoothstep(0.02, 0.09, abs(y + 0.52 - sway));
	float shimmer = 1.0 + 0.1 * sin(game_time * 22.0 + metres * 3.0) * flicker;
	vec3 col = light_color.rgb * glow + edge_color.rgb * (upper + lower) * 0.75
			+ core_color.rgb * core * (0.85 + 0.4 * wave + swell);
	float drawn = 1.0 - smoothstep(grow - 0.01, grow, x);
	float head = (1.0 - smoothstep(0.0, 0.06, abs(x - grow))) * step(grow, 0.999);
	float back = echo >= 0.0 ? exp(-pow((x - (1.0 - echo)) * length_m / 0.35, 2.0)) : 0.0;
	// Broken from the middle: nothing inside the gap, a bright rim on its edge.
	float d = abs(x - 0.5) * 2.0;
	float open = crack <= 0.0 ? 1.0 : smoothstep(crack - 0.01, crack, d);
	float rim = crack <= 0.0 ? 0.0 : (1.0 - smoothstep(0.0, 0.05, abs(d - crack - 0.02))) * step(0.001, crack);
	col = col * drawn * open * shimmer
			+ (core_color.rgb * (head * drawn + back * open) + light_color.rgb * rim) * max(1.0 - abs(y), 0.0);
	ALBEDO = col * fade;
	ALPHA = 1.0;
}
