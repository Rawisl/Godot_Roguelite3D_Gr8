shader_type spatial;
// The magic the Arcane Lance gathers: motes spiral in from the rim of a flat plane to its centre, where a glow
// swells. progress (0..1) runs the gathering and slows toward its end; fade takes it out.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.95, 0.91, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.36, 1.0, 1.0);
uniform int mote_count = 16;
uniform float mote_size = 0.045;
uniform float turns = 1.5;
uniform float intensity = 1.0;
uniform float progress = 0.0;
uniform float fade = 1.0;

float hash11(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	// Ease out: the motes rush in and slow as they meet.
	float e = 1.0 - pow(1.0 - clamp(progress, 0.0, 1.0), 2.5);
	float light = 0.0;
	for (int i = 0; i < mote_count; i++) {
		float id = float(i);
		float start_r = 0.55 + 0.45 * hash11(id);
		float mr = start_r * (1.0 - e);
		float ang = id * 6.2831853 / float(mote_count) + hash11(id + 7.0) * 6.2831853 + e * turns * 6.2831853;
		vec2 c = vec2(cos(ang), sin(ang)) * mr;
		float d = length(p - c);
		light += smoothstep(mote_size, 0.0, d) * (0.5 + 0.5 * hash11(id + 3.0));
	}
	float glow = exp(-r * r * mix(40.0, 8.0, e)) * (0.2 + e);
	float k = (light + glow) * intensity * fade * (1.0 - smoothstep(0.9, 1.0, r));
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(glow + light * 0.5, 0.0, 1.0)) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
