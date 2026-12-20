shader_type spatial;
// The taut ribbon of Spirit Line: one upright quad whose local X runs from the fox's post (UV.x 0) to the far
// post (UV.x 1) and whose local Y is its height; the effect scales it to the distance between the posts. A thin
// white-green core runs along its middle inside a jade glow, and a pattern of slanted dashes runs along it from
// the fox's post to the other. `grow` is how far it has been drawn from the fox's post (it joins the posts in
// the first moments), `crack` is the gap that opens from its middle toward the posts when it breaks, and `fade`
// dims everything. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.25, 0.85, 0.6, 1.0);
uniform vec4 core_color : source_color = vec4(0.9, 1.0, 0.95, 1.0);
// Length of the ribbon in metres, so the pattern keeps its size however far apart the posts are.
uniform float length_m = 8.0;
// Dashes a metre along the ribbon and the metres a second they run towards the far post.
uniform float dash_density = 1.4;
uniform float dash_speed = 3.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the light shimmer, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

void fragment() {
	float x = UV.x;
	float across = abs(UV.y * 2.0 - 1.0);
	float shimmer = 1.0 + 0.12 * sin(game_time * 22.0 + x * length_m * 3.0) * flicker;
	float glow = pow(1.0 - across, 2.2) * 0.55;
	float core = 1.0 - smoothstep(0.0, 0.16, across);
	// Slanted dashes running from x = 0 to x = 1: the slant comes from the distance across the ribbon.
	float phase = x * length_m * dash_density - game_time * dash_speed + across * 0.6;
	float dash = smoothstep(0.55, 0.9, fract(phase)) * (1.0 - smoothstep(0.9, 1.0, fract(phase)));
	vec3 col = light_color.rgb * (glow + dash * 0.7 * (1.0 - across)) + core_color.rgb * core * 0.9;
	// Drawn from the fox's post; the head of the drawing is a little brighter.
	float drawn = 1.0 - smoothstep(grow - 0.01, grow, x);
	float head = (1.0 - smoothstep(0.0, 0.06, abs(x - grow))) * step(grow, 0.999);
	// Broken from the middle: nothing inside the gap, a bright rim on its edge.
	float d = abs(x - 0.5) * 2.0;
	float open = crack <= 0.0 ? 1.0 : smoothstep(crack - 0.01, crack, d);
	float rim = crack <= 0.0 ? 0.0 : (1.0 - smoothstep(0.0, 0.05, abs(d - crack - 0.02))) * step(0.001, crack);
	col = col * drawn * open * shimmer + (core_color.rgb * head * drawn + light_color.rgb * rim) * (1.0 - across);
	ALBEDO = col * fade;
	ALPHA = 1.0;
}
