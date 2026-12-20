shader_type spatial;
// Orbital rings of the Arcane Singularity, one multimesh of unit tori. Each instance sets, in its
// custom data, x: how thick its tube is (1 is the mesh's own), y: a seed whose sign is the way the
// dashes run. The instance colour tints it. Dashes with a bright head run round the ring, over a dim
// base glow. SingularityFx sets game_time and fade.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

// Radius of the middle line of the tube on the unit torus mesh.
uniform float centre_radius = 0.97;
uniform float dashes = 5.0;
uniform float run_speed = 0.3;
uniform float tail_power = 1.8;
uniform float base_glow = 0.25;
uniform float brightness = 0.85;
uniform float game_time = 0.0;
uniform float fade = 1.0;

varying vec3 local_pos;
varying float v_seed;

void vertex() {
	vec3 centre = normalize(vec3(VERTEX.x, 0.0, VERTEX.z)) * centre_radius;
	VERTEX = centre + (VERTEX - centre) * INSTANCE_CUSTOM.x;
	local_pos = centre;
	v_seed = INSTANCE_CUSTOM.y;
}

void fragment() {
	float turn = fract(-atan(local_pos.z, local_pos.x) / TAU + 1.0);
	float run = sign(v_seed) * game_time * run_speed;
	float d = fract(turn * (dashes + floor(abs(v_seed)) ) - run + abs(v_seed));
	float head = pow(max(d, 0.0001), tail_power) * (1.0 - smoothstep(0.94, 1.0, d));
	float facing = abs(dot(NORMAL, VIEW));
	float lit = (base_glow + head) * mix(0.55, 1.0, facing);
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(COLOR.rgb * lit * brightness * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
