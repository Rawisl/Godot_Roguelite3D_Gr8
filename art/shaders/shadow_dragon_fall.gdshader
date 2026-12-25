shader_type spatial;
// A breath of shadow poured straight down (UmbraFall): a tube of unit height laid from a mouth to the ground, thin at the top,
// opening where it strikes.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.6, 0.38, 0.92, 1.0);
uniform vec4 glow_color : source_color = vec4(0.2, 0.07, 0.42, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
// Metres it is wide at the mouth, on its way, and where it opens on the ground, all as radii.
uniform float mouth_radius = 0.35;
uniform float body_radius = 1.0;
uniform float foot_radius = 2.6;
uniform float density : hint_range(0.0, 1.0) = 0.85;
// Set by the script, in metres of the world; front runs from 0 to 1 as it comes down.
uniform vec3 top = vec3(0.0, 6.0, 0.0);
uniform vec3 foot = vec3(0.0);
uniform float front = 1.0;
uniform float fade = 1.0;
uniform float flow = 0.0;

varying float down;
varying float round_it;

void vertex() {
	down = UV.y;
	round_it = UV.x;
	float angle = UV.x * 6.2831853;
	float wide = mix(mouth_radius, body_radius, smoothstep(0.0, 0.5, down)) + (foot_radius - body_radius) * pow(down, 7.0);
	wide *= 1.0 + 0.08 * sin(angle * 3.0 + down * 9.0 - flow * 1.3);
	VERTEX = mix(top, foot, down) + vec3(cos(angle), 0.0, sin(angle)) * wide;
}

void fragment() {
	float high = length(top - foot);
	float smoke = texture(smoke_tex, vec2(round_it * 2.0, down * high * 0.16 - flow * 0.12)).g * 0.6 + texture(smoke_tex, vec2(round_it * 1.0 + 0.3, down * high * 0.12 - flow * 0.07)).r * 0.5;
	float come = 1.0 - smoothstep(front * 1.15 - 0.15, front * 1.15, down + (smoke - 0.5) * 0.1);
	float left = smoothstep((1.0 - fade) * 1.2 - 0.2, (1.0 - fade) * 1.2 + 0.05, smoke);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, smoothstep(0.3, 0.6, smoke));
	ALBEDO = mix(color, core_color.rgb, smoothstep(0.6, 0.78, smoke) * (1.0 - down * 0.5));
	// It thins out where it opens on the ground.
	ALPHA = smoothstep(0.22, 0.5, smoke) * come * left * density * (1.0 - smoothstep(0.82, 1.0, down));
}
