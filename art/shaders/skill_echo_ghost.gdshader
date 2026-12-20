shader_type spatial;
// The Phantom Echo ghost: a pale, faint copy of the commander, brighter at its rim. fade brings it in
// and takes it out; dissolve (0..1) breaks it up into grains of light that drift up and go out. game_time
// moves the shimmer, so it holds on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.87, 0.98, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.31, 0.84, 1.0, 1.0);
uniform float body_alpha = 0.07;
uniform float rim_strength = 0.55;
// Grains of the dissolve per metre, and the width of the bright band at its edge.
uniform float grain_scale = 9.0;
uniform float edge_width = 0.12;
uniform float game_time = 0.0;
uniform float fade = 1.0;
uniform float dissolve = 0.0;

varying vec3 world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Grains are cells of the world, so they stay put while the ghost fades.
	vec3 cell = floor((world_pos + vec3(0.0, game_time * 0.6 * dissolve, 0.0)) * grain_scale);
	float n = hash31(cell);
	if (n < dissolve) {
		discard;
	}
	float edge = 1.0 - smoothstep(0.0, edge_width, n - dissolve);
	float shimmer = 0.88 + 0.12 * sin(game_time * 9.0 + world_pos.y * 4.0);
	float a = (body_alpha + rim * rim_strength) * shimmer * fade + edge * dissolve * 1.2;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(rim + edge, 0.0, 1.0)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
