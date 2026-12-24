shader_type spatial;
// The body of the lightning sword's dragon (thunder_dragon.tscn): deep violet in the shade, blue-violet in the
// light, a pale rim round every edge, and veins of lightning that jump over its skin. The mesh's colours say what
// a place is: R how much it shines by itself (eyes, teeth, tips), G how far it sways (0 root, 1 tip), B a number
// of its own, A 1 on the skin, which breaks up into lightning towards the back of the neck. All of it breaks up as it comes
// and goes. Redder than the sword's own violet, so the beast does not read as one more bolt.
render_mode unshaded, cull_back, shadows_disabled;

#include "res://art/shaders/thunder_sword.gdshaderinc"

// 0 gone, 1 all there.
uniform float grown : hint_range(0.0, 1.0) = 1.0;
// 1 for a moment as it bites.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// The wind of its flight in its own space, metres the tips are blown by.
uniform vec3 blown = vec3(0.0);
uniform float sway = 0.11;
// Where its neck is lost in lightning, along its own z.
uniform float neck_from = -0.62;
uniform float neck_to = -1.02;
uniform vec4 shade_color : source_color = vec4(0.13, 0.03, 0.34, 1.0);
uniform vec4 body_color : source_color = vec4(0.36, 0.11, 0.80, 1.0);
uniform vec4 light_color : source_color = vec4(0.63, 0.40, 1.0, 1.0);
uniform float vein_size = 0.2;
uniform float vein_width = 0.045;
uniform vec3 light_way = vec3(0.8, 0.42, -0.3);

varying vec3 at;
varying vec3 way;
varying vec4 what;

void vertex() {
	what = COLOR;
	at = VERTEX;
	way = NORMAL;
	float tip = COLOR.g * COLOR.g;
	float beat = clock * 9.0 - COLOR.g * 3.4 + COLOR.b * 6.2831853;
	VERTEX += (vec3(sin(beat), cos(beat * 0.83 + 1.0), 0.0) * sway + blown) * tip;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 up = normalize((VIEW_MATRIX * vec4(light_way, 0.0)).xyz);
	float lit = dot(n, up) * 0.5 + 0.5;
	float steps = smoothstep(0.38, 0.50, lit) * 0.5 + smoothstep(0.74, 0.86, lit) * 0.5;
	float edge = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.6);
	vec3 body = mix(shade_color.rgb, body_color.rgb, smoothstep(0.0, 0.5, steps));
	body = mix(body, light_color.rgb, smoothstep(0.5, 1.0, steps));
	// The roots of the mane lie in the dark.
	body = mix(body, shade_color.rgb, (1.0 - smoothstep(0.0, 0.35, what.g)) * step(0.02, what.g) * 0.6);
	// Veins: lines of equal height of a cloud, taken along the side or the top of the head, that jump.
	vec3 side = abs(normalize(way));
	vec2 on = side.x > side.y ? at.zy : at.xz;
	float jump = floor(clock * jumps * 0.45);
	float level = texture(noise_tex, on * vein_size + vec2(jump * 0.137, jump * 0.071)).r + (texture(noise_tex, on * vein_size * 3.5 + jump * 0.31).b - 0.5) * 0.16;
	float line = abs(fract(level * 2.0) - 0.5) * 2.0;
	// Never thinner than a pixel or so on the screen.
	float wide = clamp(fwidth(level) * 5.0, 0.012, vein_width * 3.0);
	float where = smoothstep(0.42, 0.62, texture(noise_tex, on * 0.31 + vec2(clock * 0.21, jump * 0.05)).b);
	float vein = (1.0 - smoothstep(wide * 0.5, wide, line)) * where * (1.0 - what.g);
	float halo = exp(-line / 0.14) * where * 0.5 * (1.0 - what.g);
	body = mix(body, light_color.rgb, clamp(halo + edge * 0.8, 0.0, 1.0));
	vec3 bright = core_color.rgb * core_gain;
	float shine = clamp(what.r * what.r * 1.05 + smoothstep(0.55, 0.95, edge) * 0.55, 0.0, 1.0);
	vec3 rgb = mix(body, mix(light_color.rgb, bright, what.r), shine);
	rgb = mix(rgb, bright, clamp(vein + flash * 0.75, 0.0, 1.0));
	// Broken up: the back of the neck and whatever is not there yet.
	float lump = texture(noise_tex, on * 0.55 + jump * 0.19).r * 0.65 + texture(noise_tex, on * 1.9 + jump * 0.11).b * 0.35;
	float neck = smoothstep(neck_from, neck_to, at.z) * what.a;
	float gone = max(neck, 1.0 - grown * 1.25) - lump * 0.9;
	if (gone > 0.0) {
		discard;
	}
	rgb = mix(bright, rgb, smoothstep(0.0, 0.09, -gone));
	ALBEDO = rgb * brightness;
}
