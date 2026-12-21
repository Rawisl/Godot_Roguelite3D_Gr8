shader_type spatial;
// One leg of the beam of Mirror Array, drawn as a MultiMesh instance (INSTANCE_CUSTOM.x is the seconds since the
// leg started, negative before it, y the gain (the way back is brighter and thicker), z the leg's length in metres,
// w how strongly the faint guide of the path shows before the beam comes). The quad's local X runs from where the
// leg starts (UV.x 0) to where it ends (UV.x 1). Three layers: a thin white core, a wider violet body and a faint
// afterimage that lingers; every spot the beam has passed fades out over trail_life seconds, the core first.
// `upright` 1 is the thin ribbon standing at body height, 0 the band on the ground, as wide as the beam that hits
// (its edge is the edge of the quad). `fade` dims everything, `flicker` 0 lowers the core.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.72, 0.6, 1.0, 1.0);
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
	float guide = v_custom.w;
	float head = age / leg_time;
	float u = UV.x;
	float across = abs(UV.y * 2.0 - 1.0);
	float thick = gain > 1.0 ? 1.0 : 0.0;
	// How long ago the beam passed this spot; nothing before it has got here.
	float since = age - u * leg_time;
	float painted = step(0.0, since) * step(0.0, age);
	float left = clamp(1.0 - since / trail_life, 0.0, 1.0);
	float core = (1.0 - smoothstep(0.03, 0.1 + 0.08 * thick, across)) * pow(left, 3.0);
	float body = (1.0 - smoothstep(0.2, 0.45 + 0.2 * thick, across)) * pow(left, 1.8);
	float after = pow(max(1.0 - across, 0.0), 2.0) * left * 0.3;
	float ground = (1.0 - smoothstep(0.65, 1.0, across)) * 0.3 * pow(left, 1.6);
	float shape = mix(ground + after * 0.6, body * 0.7 + after, upright);
	vec3 col = (light_color.rgb * shape + core_color.rgb * core * mix(0.3, 1.0, upright) * mix(0.7, 1.0, flicker)) * painted;
	// The head of the beam is the brightest spot.
	float tip = exp(-pow((u - head) * length_m / 0.3, 2.0)) * step(head, 1.0) * step(0.0, head);
	col += core_color.rgb * tip * (1.0 - across) * mix(0.5, 1.0, flicker);
	col += light_color.rgb * guide * (1.0 - smoothstep(0.02, 0.08, across)) * step(age, 0.0) * upright;
	ALBEDO = col * gain * fade;
	ALPHA = 1.0;
}
