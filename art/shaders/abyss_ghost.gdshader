shader_type spatial;
// The shape a body leaves behind it: a dark silhouette with burning edges that comes apart in flakes. Also the violet
// copy that repeats a cut.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, fog_disabled;

uniform vec4 fill_color : source_color = vec4(0.1, 0.01, 0.05, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.25, 0.3, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.7;
uniform float rim_power = 1.6;
// Flakes a metre, and how bright they burn where they come off.
uniform float flakes = 2.2;
uniform float burn : hint_range(0.0, 3.0) = 1.3;
// Set by the script, 1 to 0.
uniform float fade = 1.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void fragment() {
	// Whole at first; then it goes in big flakes, all of a part at about the same time.
	float flake = hash(floor(at * flakes));
	float left = flake * 0.6 + 0.4 - (1.0 - fade);
	if (left < 0.0) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float edge = (1.0 - smoothstep(0.0, 0.12, left)) * step(fade, 0.98);
	ALBEDO = mix(fill_color.rgb, rim_color.rgb * burn, clamp(rim + edge, 0.0, 1.0));
	ALPHA = clamp(fill_alpha + rim * (1.0 - fill_alpha) + edge, 0.0, 1.0);
}
