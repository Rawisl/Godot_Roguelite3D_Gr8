// The skin of the lightning sword's dragon, for its head (thunder_sword_dragon.gdshader) and its body
// (thunder_sword_dragon_body.gdshader): deep violet in the shade, blue-violet in the light, a glint where the light
// slides over it, a pale rim round every edge, and veins of lightning that jump over it. The mesh's colours say what
// a place is: R how much it shines by itself (eyes, teeth, tips), G how far it sways (0 root, 1 tip), B a number
// of its own, A 1 on the skin. All of it breaks up into lightning as it comes and goes. Redder than the sword's own violet, so
// the beast does not read as one more bolt.
#include "res://art/shaders/thunder_sword.gdshaderinc"

// 0 gone, 1 all there.
uniform float grown : hint_range(0.0, 1.0) = 1.0;
// 1 for a moment as it bites.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// The wind of its flight, metres the tips are blown by.
uniform vec3 blown = vec3(0.0);
uniform float sway = 0.11;
uniform vec4 shade_color : source_color = vec4(0.10, 0.025, 0.29, 1.0);
uniform vec4 body_color : source_color = vec4(0.33, 0.11, 0.76, 1.0);
uniform vec4 light_color : source_color = vec4(0.63, 0.40, 1.0, 1.0);
uniform float gloss = 0.55;
uniform float vein_size = 0.2;
uniform float vein_width = 0.045;
// Who is inside it, in the world, and in w how many metres round them the skin in front is seen through; 0 for nobody.
uniform vec4 rider = vec4(0.0);
uniform vec3 light_way = vec3(0.8, 0.42, -0.3);

vec3 swayed(vec4 what) {
	float tip = what.g * what.g;
	float beat = clock * 9.0 - what.g * 3.4 + what.b * 6.2831853;
	return (vec3(sin(beat), cos(beat * 0.83 + 1.0), 0.0) * sway + blown) * tip;
}

// The skin at a place, `on` metres on its surface, with the normal and the eye as the camera sees them. bare is
// how much of the light on it is its own colour; bright its light, for whatever glows.
vec3 dragon_skin(vec3 n, vec3 eye, vec3 sun, vec4 what, vec2 on, float deep, float glowing, out vec3 bright) {
	bright = core_color.rgb * core_gain;
	float lit = dot(n, sun) * 0.5 + 0.5;
	float steps = smoothstep(0.30, 0.56, lit) * 0.5 + smoothstep(0.66, 0.90, lit) * 0.5;
	float edge = pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 2.6);
	vec3 body = mix(shade_color.rgb, body_color.rgb, smoothstep(0.0, 0.5, steps));
	body = mix(body, light_color.rgb, smoothstep(0.5, 1.0, steps));
	body = mix(body, shade_color.rgb, deep);
	body += light_color.rgb * pow(clamp(dot(n, normalize(sun + eye)), 0.0, 1.0), 26.0) * gloss * (1.0 - deep);
	// Veins: lines of equal height of a cloud that jump from shape to shape.
	float jump = floor(clock * jumps * 0.45);
	float level = texture(noise_tex, on * vein_size + vec2(jump * 0.137, jump * 0.071)).r + (texture(noise_tex, on * vein_size * 3.5 + jump * 0.31).b - 0.5) * 0.16;
	float line = abs(fract(level * 2.0) - 0.5) * 2.0;
	// Never thinner than a pixel or so on the screen.
	float wide = clamp(fwidth(level) * 5.0, 0.012, vein_width * 3.0);
	// Struck, it has them all over.
	float where = smoothstep(0.42 - flash * 0.25, 0.62 - flash * 0.25, texture(noise_tex, on * 0.31 + vec2(clock * 0.21, jump * 0.05)).b);
	float vein = (1.0 - smoothstep(wide * 0.5, wide, line)) * where * (1.0 - what.g);
	float halo = exp(-line / 0.14) * where * 0.5 * (1.0 - what.g);
	body = mix(body, light_color.rgb, clamp(halo + edge * 0.8, 0.0, 1.0));
	float shine = clamp(what.r * what.r * 1.05 + smoothstep(0.55, 0.95, edge) * 0.55, 0.0, 1.0);
	vec3 rgb = mix(body, mix(light_color.rgb, bright, what.r), shine);
	return mix(rgb, bright, clamp(vein + glowing + flash * 0.12, 0.0, 1.0));
}

// True where the skin is left out so that whoever is inside shows: pixel by pixel, the more so the squarer it faces the camera.
// here is the place as the camera sees it, seen that of the rider.
bool is_window(vec3 here, vec3 seen, vec3 n, vec3 eye, vec2 pixel) {
	if (rider.w <= 0.0 || here.z < seen.z - 0.3) {
		return false;
	}
	float near = 1.0 - smoothstep(rider.w * 0.62, rider.w, distance(here.xy, seen.xy));
	float open = near * smoothstep(0.02, 0.3, clamp(dot(n, eye), 0.0, 1.0)) * 0.97;
	return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715)))) < open;
}

// How deep a place is in what is still whole, less than 0 where it is broken up already. there: 0 gone, 1 whole.
float whole(vec2 on, float there) {
	float jump = floor(clock * jumps * 0.45);
	float lump = texture(noise_tex, on * 0.55 + jump * 0.19).r * 0.65 + texture(noise_tex, on * 1.9 + jump * 0.11).b * 0.35;
	return lump * 0.9 - (1.0 - there * 1.25);
}
