shader_type spatial;
// Shell of a dragon's egg: cracks that open and glow as it ripens, and the whole shell lit from inside while it burns.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 shell_color : source_color = vec4(0.8, 0.72, 0.58, 1.0);
uniform vec4 crack_color : source_color = vec4(1.0, 0.36, 0.05, 1.0);
uniform float crack_energy = 1.6;
uniform float heat_energy = 0.5;
uniform float crack_width = 0.09;
// Cells round the shell and from top to bottom.
uniform vec2 cells = vec2(9.0, 6.0);
// Set per mesh (DragonEgg), 0 to 1.
uniform float ripe = 0.0;
uniform float heat = 0.0;

// The same on both sides of the seam.
vec2 corner(vec2 cell) {
	cell.x = mod(cell.x, cells.x);
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * cells;
	vec2 cell = floor(p);
	vec2 inside = fract(p);
	float near = 9.0;
	float next = 9.0;
	float own = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 step_to = vec2(float(x), float(y));
			vec2 spot = corner(cell + step_to);
			float gap = length(step_to + spot - inside);
			if (gap < near) {
				next = near;
				near = gap;
				own = spot.x;
			} else if (gap < next) {
				next = gap;
			}
		}
	}
	// Each plate's edge opens at its own time.
	float open = smoothstep(own * 0.6, own * 0.6 + 0.4, ripe);
	float crack = (1.0 - smoothstep(crack_width * 0.4, crack_width, next - near)) * open;
	ALBEDO = mix(shell_color.rgb, crack_color.rgb, crack);
	ROUGHNESS = 0.85;
	EMISSION = crack_color.rgb * (crack * crack_energy + heat * heat_energy);
}
