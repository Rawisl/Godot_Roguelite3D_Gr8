shader_type canvas_item;
// A light impact frame: while a hit stop holds, the picture leans towards ink and warm paper, with thin lines running at the blow.
// strength 0 shows the screen untouched.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 ink : source_color = vec4(0.05, 0.03, 0.05, 1.0);
uniform vec4 paper : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// How far the picture goes over to ink and paper at full strength, and how dark the lines are.
uniform float depth : hint_range(0.0, 1.0) = 0.5;
uniform float lines : hint_range(0.0, 1.0) = 0.35;
// Where the blow is on the screen (0 to 1), and the width of the screen over its height.
uniform vec2 centre = vec2(0.5, 0.5);
uniform float aspect = 1.78;
uniform float seed = 0.0;

float hash(float n) {
	return fract(sin(n * 78.233 + seed * 13.0) * 43758.5453);
}

void fragment() {
	vec3 seen = texture(screen_tex, SCREEN_UV).rgb;
	float light = dot(seen, vec3(0.299, 0.587, 0.114));
	vec3 drawn = mix(ink.rgb, paper.rgb, smoothstep(0.08, 0.6, light));
	vec2 off = (SCREEN_UV - centre) * vec2(aspect, 1.0);
	float cell = (atan(off.y, off.x + 0.00001) / TAU + 0.5) * 90.0;
	float line = step(0.72, hash(floor(cell))) * (1.0 - smoothstep(0.1, 0.45, abs(fract(cell) - 0.5)));
	line *= smoothstep(0.3, 0.85, length(off) + 0.25 * (hash(floor(cell) + 200.0) - 0.5));
	COLOR = vec4(mix(mix(seen, drawn, depth * strength), ink.rgb, line * lines * strength), 1.0);
}
