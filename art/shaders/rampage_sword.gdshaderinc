// Shared by the effects of Ma Kiếm (rampage_sword_*.gdshader): the noise they are torn with and their colours, a light
// that goes from white over mint to jade, and black ink. The ink covers what is behind it, the light only adds.
// noise_tex tiles; its channels are three different noises spread evenly over 0..1: R soft clouds, G thin
// veins, B small lumps.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 white_color : source_color = vec4(0.937, 1.0, 0.973, 1.0);
uniform vec4 mint_color : source_color = vec4(0.514, 0.969, 0.753, 1.0);
uniform vec4 jade_color : source_color = vec4(0.122, 0.624, 0.455, 1.0);
uniform vec4 deep_color : source_color = vec4(0.039, 0.239, 0.188, 1.0);
uniform vec4 ink_color : source_color = vec4(0.027, 0.031, 0.043, 1.0);
uniform float brightness = 1.0;
uniform float white_gain = 1.35;
// Seconds of game time: the script counts them, so it holds on Pause and follows the game speed.
uniform float clock = 0.0;

// 0 the jade dark of a stroke's rim, 1 its white middle.
vec3 mint_ramp(float light) {
	vec3 c = mix(deep_color.rgb, jade_color.rgb, smoothstep(0.0, 0.35, light));
	c = mix(c, mint_color.rgb, smoothstep(0.3, 0.65, light));
	return mix(c, white_color.rgb * white_gain, smoothstep(0.65, 1.0, light));
}

// Lays ink of that cover over what has been drawn so far (premultiplied).
vec4 under_ink(vec4 acc, float cover) {
	return vec4(ink_color.rgb * cover, cover) + acc * (1.0 - cover);
}
