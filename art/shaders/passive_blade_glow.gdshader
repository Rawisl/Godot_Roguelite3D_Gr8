shader_type spatial;
// Light on the commander's blade from a passive card: a thin capsule laid along the blade, local +Y from the
// hilt to the tip. `run` is how far from the hilt the light has spread (0 to 1); a bright head rides its front
// while it spreads, and the edge seen side on glows more than the face. Added to what is behind.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.92, 0.65, 1.0);
uniform float strength = 1.0;
uniform float run = 1.0;
uniform float head_width = 0.08;
// A glint of light on its way up the blade: 0 at the hilt, 1 at the tip, outside of that none.
uniform float glint = -1.0;
// 1 normal, 0 when flashing is reduced: no white head.
uniform float flicker = 1.0;

void fragment() {
	// The capsule's V runs from its top (the tip) down to the hilt.
	float along = 1.0 - UV.y;
	float lit = 1.0 - smoothstep(run - 0.04, run + 0.02, along);
	float head = exp(-pow((along - run) / head_width, 2.0)) * (1.0 - step(0.999, run));
	head += exp(-pow((along - glint) / head_width, 2.0)) * step(0.0, glint);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.92, 1.0, along));
	vec3 colour = glow_color.rgb * (lit * (0.35 + 0.65 * rim) + head * 1.5) + vec3(1.0) * head * 0.6 * flicker;
	ALBEDO = clamp(colour * strength * ends, vec3(0.0), vec3(3.0));
}
