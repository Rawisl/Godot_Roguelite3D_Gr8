shader_type spatial;
// Rings that close in on the middle with streaks turning into it: life drawn out of the commander or taken in by a
// demon. Local metres.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script (demon_ground_sign.gd): metres, then 0 to 1 over its time, seconds, and 1 to 0 as it lets go.
uniform float reach = 3.0;
uniform float share = 0.0;
uniform float age = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
// Rings that run in over the whole time.
uniform float rings = 1.0;
uniform float ring_width = 0.16;
uniform float streaks = 9.0;
// Turns a streak bends on its way in, and how fast it runs.
uniform float twist = 0.35;
uniform float run_speed = 1.8;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float r = length(at) / reach;
	float ring_at = abs(fract(r + share * rings + 0.5) - 0.5) * reach;
	float ring = 1.0 - smoothstep(ring_width * 0.3, ring_width, ring_at);
	float turn = (atan(at.x, at.y) / 6.2831853 + r * twist) * streaks;
	float shift = fract(sin(mod(floor(turn), streaks) * 91.7 + seed) * 437.5);
	float thin = 1.0 - smoothstep(0.05, 0.2, abs(fract(turn) - 0.5));
	float streak = thin * smoothstep(0.55, 0.95, fract(r + age * run_speed + shift));
	float within = smoothstep(0.12, 0.3, r) * (1.0 - smoothstep(0.86, 1.0, r));
	ALBEDO = mix(glow_color.rgb, core_color.rgb, ring * 0.7);
	ALPHA = max(ring * 0.9, streak * 0.65) * within * fade;
}
