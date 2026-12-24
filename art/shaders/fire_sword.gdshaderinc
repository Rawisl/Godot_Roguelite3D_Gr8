// Shared by the fire sword's effects (fire_sword_*.gdshader): the noise they are torn with and the colours
// fire goes through as it cools, from white-yellow over orange to dark red and soot.
// noise_tex tiles; its channels are three different noises, each spread evenly over 0..1, so cutting one at
// a value keeps the same share of it everywhere. R is soft clouds, G thin veins, B small lumps.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 core_color : source_color = vec4(1.0, 0.933, 0.659, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.608, 0.114, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.325, 0.031, 1.0);
uniform vec4 deep_color : source_color = vec4(0.588, 0.086, 0.02, 1.0);
uniform vec4 soot_color : source_color = vec4(0.09, 0.031, 0.02, 1.0);
// The strands of the last blow that burn blue-violet, and how much of them show it.
uniform vec4 cool_color : source_color = vec4(0.36, 0.22, 1.0, 1.0);
uniform float cool_share : hint_range(0.0, 1.0) = 0.0;
// How bright the fire is, and how much brighter its hottest part. Kept low: the level's ACES tonemap turns a
// bright orange into lemon yellow and then white.
uniform float brightness = 1.05;
uniform float core_gain = 1.7;
// Seconds of game time: the script counts them, so the fire holds on Pause and follows the game speed.
uniform float clock = 0.0;

vec3 fire_ramp(float heat) {
	vec3 c = mix(soot_color.rgb, deep_color.rgb, smoothstep(0.0, 0.25, heat));
	c = mix(c, flame_color.rgb, smoothstep(0.2, 0.48, heat));
	c = mix(c, hot_color.rgb, smoothstep(0.45, 0.72, heat));
	return mix(c, core_color.rgb * core_gain, smoothstep(0.76, 1.0, heat));
}

// How much of what lies behind the fire is hidden: soot hides it, hot fire mostly adds light.
float fire_cover(float heat) {
	return mix(0.9, 0.7, smoothstep(0.1, 0.9, heat));
}
