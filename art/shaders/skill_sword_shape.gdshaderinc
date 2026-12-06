// Longsword outline shared by the ghost sword and its black impact-frame look: blade with a
// point, cross guard, grip and pommel, drawn on one quad whose +Y runs from the point (bottom
// edge) to the pommel (top edge) and whose width is the guard.

// Shape, as parts of the quad: where the blade ends and the guard starts (from the point), the
// guard and grip ends, the blade's half width, the point's length, the guard's and grip's half
// widths, and the pommel's radius.
uniform float blade_end = 0.72;
uniform float guard_end = 0.77;
uniform float grip_end = 0.92;
uniform float blade_half = 0.14;
uniform float point_len = 0.14;
uniform float guard_half = 0.48;
uniform float grip_half = 0.07;
uniform float pommel_r = 0.045;

// Distance-like measure to the outline at uv (quad UV): below 0 inside the sword.
float sword_shape(vec2 uv) {
	float x = uv.x - 0.5;
	float v = 1.0 - uv.y;
	float d = 1.0;
	if (v < blade_end) {
		d = abs(x) - blade_half * clamp(v / max(point_len, 0.001), 0.0, 1.0);
	} else if (v < guard_end) {
		d = abs(x) - guard_half * (1.0 - 0.25 * abs(x) / max(guard_half, 0.001));
	} else if (v < grip_end) {
		d = abs(x) - grip_half;
	}
	float pommel = length(vec2(x, v - (grip_end + pommel_r * 0.9))) - pommel_r;
	return min(d, pommel);
}
