// What the relief textures of the dark point hold: R, G how steep the ground falls, B how high it lies, A its cover.
// It is only shown by light and by looking into the cracks, the ground itself stays level.

// Metres from the surface to the bottom of a crack.
uniform float crack_depth : hint_range(0.0, 0.2) = 0.07;
// How strongly the light picks out the relief; 1 is what crack_depth gives.
uniform float relief : hint_range(0.0, 3.0) = 1.0;
// How dark the bottom of a crack is; 1 is black.
uniform float crack_shade : hint_range(0.0, 1.0) = 0.55;
// 0 leaves out the look into the cracks, which phones do.
uniform float parallax : hint_range(0.0, 1.0) = 1.0;

// Steepest fall the textures hold, in crack depths a metre, and the height of the top of a pebble.
const float SLOPE = 24.0;
const float TOP = 0.5;
// Plates lying a little lower than the next are no cracks.
const float LEVEL = 0.14;
// Metres on the ground that one pixel covers from which the look into the cracks fades, and where it is gone.
const vec2 FAR_PIXEL = vec2(0.05, 0.1);

vec2 slope_of(vec4 stored) {
	return (stored.rg * 255.0 - 127.5) / 127.5 * SLOPE;
}

float depth_of(vec4 stored) {
	return max(1.0 - stored.b * (1.0 + TOP) - LEVEL, 0.0) / (1.0 - LEVEL);
}

// Deepest a look goes here. across, down: what one pixel covers.
float look_depth(vec2 across, vec2 down) {
	return crack_depth * parallax * (1.0 - smoothstep(FAR_PIXEL.x, FAR_PIXEL.y, max(length(across), length(down))));
}

vec2 look_lean(vec3 to_eye) {
	return -to_eye.xz / max(to_eye.y, 0.25);
}

vec3 relief_normal(vec2 slope) {
	vec2 fall = slope * crack_depth * relief;
	return normalize(vec3(-fall.x, 1.0, -fall.y));
}

// How a texture lies on the ground: turns metres on it into its UV. across, down: what one pixel covers on the ground.
mat2 uv_from_ground(vec2 uv, vec2 across, vec2 down) {
	mat2 pixel = mat2(across, down);
	if (abs(determinant(pixel)) < 1e-10) {
		return mat2(0.0);
	}
	return mat2(dFdx(uv), dFdy(uv)) * inverse(pixel);
}
