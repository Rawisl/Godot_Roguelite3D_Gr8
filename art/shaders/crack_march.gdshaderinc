// Looks down into the cracks of ground that is level: follows the eye below the surface until it meets the painted
// bottom, so a crack has walls that turn with the camera. Ground without a crack costs one look.
// The shader that includes it says before it what lies there:
//   struct Spot { ... };
//   float depth_below(vec2 offset, Spot spot)   0 the surface, 1 the bottom, offset metres from the spot

const int CRACK_STEPS = 6;

// How far to shift what is painted at this spot, in metres. lean: metres the look goes sideways for each metre down.
// above: how deep the spot itself lies, which the caller has looked up already. No shift, and what the caller found
// there holds.
vec2 crack_shift(vec2 lean, float deep, float above, Spot spot) {
	if (deep <= 0.0 || above <= 0.0) {
		return vec2(0.0);
	}
	float last = 0.0;
	for (int i = 1; i <= CRACK_STEPS; i++) {
		float down = float(i) / float(CRACK_STEPS);
		float left = depth_below(lean * deep * down, spot) - down;
		if (left <= 0.0) {
			last = mix(last, down, above / max(above - left, 0.0001));
			break;
		}
		last = down;
		above = left;
	}
	return lean * deep * last;
}
