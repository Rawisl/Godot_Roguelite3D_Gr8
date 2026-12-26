// Random numbers for the ground shaders, looked up instead of worked out: every pixel of the ground asks for dozens,
// and working each one out took a small graphics card longer than the rest of the map. It also gives every card the
// same ground, which sin() of large numbers did not.
// The numbers come from tools/ground/bake_ground_maps.tscn: R and G are two that have nothing to do with each other,
// one pixel for each cell. The same cells come round again after 256.
uniform sampler2D cell_noise : filter_linear, repeat_enable;

const float NOISE_CELLS = 256.0;

// Two random numbers of a whole cell, 0 to 1.
vec2 cell_pair(vec2 cell) {
	return texelFetch(cell_noise, ivec2(cell) & ivec2(255), 0).rg;
}

// Soft noise, 0 to 1: the numbers of the four cells round the point, blended. The blend is the texture filter's.
float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), point - cell);
	return textureLod(cell_noise, (cell + blend + 0.5) / NOISE_CELLS, 0.0).r;
}
