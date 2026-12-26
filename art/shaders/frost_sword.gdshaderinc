// Shared by the ice sword's effects (frost_sword_*.gdshader): the noise they are torn with and their colours,
// from the white of an edge over pale and clear blue to the deep blue of a hollow, and the grey-blue of mist.
// noise_tex tiles; its channels are three different noises spread evenly over 0..1: R soft clouds, G thin
// veins, B small lumps.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 white_color : source_color = vec4(0.93, 0.98, 1.0, 1.0);
uniform vec4 pale_color : source_color = vec4(0.624, 0.847, 1.0, 1.0);
uniform vec4 ice_color : source_color = vec4(0.243, 0.6, 0.945, 1.0);
uniform vec4 deep_color : source_color = vec4(0.067, 0.231, 0.561, 1.0);
uniform vec4 mist_color : source_color = vec4(0.502, 0.698, 0.949, 1.0);
uniform float brightness = 1.05;
uniform float white_gain = 1.5;
// Seconds of game time: the script counts them, so the ice holds on Pause and follows the game speed.
uniform float clock = 0.0;

// 0 a hollow in the ice, 1 its white edge.
vec3 ice_ramp(float light) {
	vec3 c = mix(deep_color.rgb, ice_color.rgb, smoothstep(0.0, 0.4, light));
	c = mix(c, pale_color.rgb, smoothstep(0.35, 0.7, light));
	return mix(c, white_color.rgb * white_gain, smoothstep(0.7, 1.0, light));
}
