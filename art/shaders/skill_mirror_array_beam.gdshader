shader_type spatial;
// One leg of the beam of Mirror Array, drawn as a MultiMesh instance (INSTANCE_CUSTOM.x is the seconds since the
// leg started, negative before it, y the gain (the way back is brighter), z the leg's length in metres). The
// quad's local X runs from where the leg starts (UV.x 0) to where it ends (UV.x 1). The beam is drawn along it
// in leg_time seconds; every spot it has passed fades out over trail_life seconds, so the leg leaves a fading
// zigzag. `upright` 1 is the thin ribbon standing at body height, 0 the band on the ground, as wide as the beam
// that hits (its edge is the edge of the quad). `fade` dims everything, `flicker` 0 lowers the core.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.79, 0.55, 0.96, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float upright : hint_range(0.0, 1.0) = 0.0;
uniform float leg_time = 0.12;
uniform float trail_life = 0.6;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float age = v_custom.x;
	float gain = v_custom.y;
	float length_m = max(v_custom.z, 0.01);
	float head = age / leg_time;
	float u = UV.x;
	float across = abs(UV.y * 2.0 - 1.0);
	// How long ago the beam passed this spot; nothing before it has got here.
	float since = age - u * leg_time;
	float painted = step(0.0, since) * step(0.0, age);
	float life = pow(clamp(1.0 - since / trail_life, 0.0, 1.0), 1.6) * painted;
	float glow = pow(1.0 - across, 2.2);
	float band = (1.0 - smoothstep(0.65, 1.0, across)) * 0.35;
	float core = 1.0 - smoothstep(0.0, 0.16, across);
	float shape = mix(band + glow * 0.5, glow * 0.8, upright);
	vec3 col = light_color.rgb * shape + core_color.rgb * core * mix(0.35, 0.9, upright) * mix(0.7, 1.0, flicker);
	// The head of the beam is the brightest spot.
	float tip = exp(-pow((u - head) * length_m / 0.3, 2.0)) * step(head, 1.0) * step(0.0, head);
	col += core_color.rgb * tip * (1.0 - across) * mix(0.5, 1.0, flicker);
	ALBEDO = col * life * gain * fade;
	ALPHA = 1.0;
}
