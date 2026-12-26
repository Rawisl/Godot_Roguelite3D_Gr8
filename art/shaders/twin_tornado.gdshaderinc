// Shared by the whirlwinds of the twin blades (twin_tornado_*.gdshader): the noise they are torn with and their
// colours, from the near black of a hollow over indigo and violet to the pink-white of a rim, and the blue of what
// is left at the end.
// noise_tex tiles; its channels are three different noises spread evenly over 0..1: R soft clouds, G thin veins,
// B small lumps.
// All whirlwinds are drawn in one go, an instance of a MultiMesh each (TwinTornadoField), so what differs between them
// comes with the instance: INSTANCE_CUSTOM is how far it is there (0 to 1), the seconds since the light struck (below 0
// before) and the metres its top hangs behind its foot; COLOR is how far it is torn away, how white it burns, the
// seconds since it broke up (below 0 while it lives) and a number of its own.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 hollow_color : source_color = vec4(0.051, 0.063, 0.22, 1.0);
uniform vec4 body_color : source_color = vec4(0.184, 0.22, 0.722, 1.0);
uniform vec4 light_color : source_color = vec4(0.42, 0.49, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.702, 0.678, 1.0, 1.0);
uniform vec4 white_color : source_color = vec4(0.957, 0.965, 1.0, 1.0);
uniform vec4 blue_color : source_color = vec4(0.122, 0.302, 0.949, 1.0);
uniform vec4 wind_color : source_color = vec4(0.612, 0.651, 0.82, 1.0);
uniform float brightness = 1.05;
// Seconds of game time: the script counts them, so the wind holds on Pause and follows the game speed.
uniform float clock = 0.0;

// The clock of one whirlwind: no two of them turn alike.
float own_clock(float own) {
	return clock + own * 40.0;
}

// Turns a place round the upright axis, against the clock seen from above: the way the wind goes.
vec3 turned(vec3 p, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec3(c * p.x + s * p.z, p.y, c * p.z - s * p.x);
}

// How far the middle of the wind is pushed aside at a height, in metres.
vec2 bent(float height, vec2 lean, float now) {
	float up = max(height, 0.0);
	return lean * pow(up / 2.7, 1.5) + vec2(sin(now * 3.1 + up * 1.7), cos(now * 2.6 + up * 2.1)) * 0.055 * smoothstep(0.1, 1.0, up);
}
