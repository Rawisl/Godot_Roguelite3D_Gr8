// What all of the Brood Queen's fire has in common: its colours, the noise it is torn with (brood_fire_noise: R clouds,
// G distance from a crack, B wisps drawn out along V) and how heat turns into light. Everything that burns is blended
// with premultiplied alpha: the hot part only adds light, the dying part covers what is behind it like smoke.

uniform vec4 core_color : source_color = vec4(0.97, 0.89, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.71, 0.21, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.12, 0.02, 0.22, 1.0);
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

float torn_by(float amount, float body, float soft) {
	return smoothstep(amount, amount + soft, body);
}

// heat: 0 smoke, 0.5 full colour, 1 the white of the core. body: how much of it there is, 0 to 1.
vec4 burn(float heat, float body) {
	vec3 smoke = ink_color.rgb * 0.55;
	vec3 color = mix(smoke, glow_color.rgb * 0.42, smoothstep(0.08, 0.36, heat));
	color = mix(color, glow_color.rgb, smoothstep(0.34, 0.64, heat));
	color = mix(color, mix(glow_color.rgb, core_color.rgb, 0.42), smoothstep(0.7, 0.92, heat));
	color = mix(color, core_color.rgb, smoothstep(0.95, 1.2, heat));
	float covers = mix(0.8, 0.5, smoothstep(0.12, 0.9, heat));
	return vec4(color * body * mix(0.8, 1.0, smoothstep(0.1, 0.5, heat)), body * covers);
}
