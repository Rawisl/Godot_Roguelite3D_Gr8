shader_type canvas_item;
// The dark the abyss eye lays over the picture: it closes in from the rim and stays thinner in the middle, where the
// fight is.

// Set by the script: how far the eye is open.
uniform float share : hint_range(0.0, 1.0) = 1.0;
// How much of the dark the middle of the picture takes.
uniform float middle : hint_range(0.0, 1.0) = 0.4;

void fragment() {
	float r = length(UV - 0.5) * 1.4142;
	float near = mix(1.0, 0.25, share);
	COLOR.a *= mix(middle * share, 1.0, smoothstep(near - 0.25, near + 0.35, r));
}
