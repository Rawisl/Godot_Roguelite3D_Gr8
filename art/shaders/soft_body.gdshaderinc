// Bends a body that hangs from its own origin down along -Y, as its inertia has it (SoftBody in GDScript does the same sum for
// what is fixed to it). Nothing is bent while bend_length is 0.

uniform float bend_length = 0.0;
// Metres its middle and its lower end are off their place, and radians its lower end is turned.
uniform vec3 bend_mid = vec3(0.0);
uniform vec3 bend_low = vec3(0.0);
uniform float bend_twist = 0.0;
// How much its sides swell and sink by themselves, in metres, and the time that moves them.
uniform float crawl = 0.0;
uniform float crawl_clock = 0.0;

vec3 bent(vec3 place) {
	if (bend_length <= 0.0) {
		return place;
	}
	float down = clamp(-place.y / bend_length, 0.0, 1.2);
	float turn = bend_twist * down;
	place.xz = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * place.xz;
	// By where it is, not by the face it belongs to: the body stays whole.
	float around = atan(place.z, place.x);
	float swell = sin(around * 3.0 + place.y * 2.6 + crawl_clock * 2.1) * 0.6 + sin(around * 5.0 - place.y * 4.1 - crawl_clock * 1.3) * 0.4;
	place.xz *= 1.0 + swell * crawl;
	return place + bend_mid * 2.0 * down * (1.0 - down) + bend_low * down * down;
}
