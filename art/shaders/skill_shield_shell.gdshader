shader_type spatial;
// The shell of the Spirit Shield: a glassy dome round the commander, brighter at its rim, with a faint
// scale pattern and a slow shimmer. Each blocked blow lights a spot on the side it came from and sends
// a ring over the shell from there. cracks (0 to 1) grows as the shield takes its blows and shows as
// bright fissures. grow swells the shell and fade makes it come in and go out. game_time moves it, so it
// holds on Pause. The mesh is a sphere that is not turned, so its model-space direction is the world's.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.28, 1.0);
uniform float body_alpha = 0.07;
uniform float scale_lines = 0.35;
uniform float cracks = 0.0;
// Size of the cracked cells (bigger is more, smaller pieces) and the width of a crack.
uniform float crack_scale = 2.0;
uniform float crack_width = 0.045;
// Direction (from the centre) of the last blocked blow, and how fresh it is (1 just now, 0 gone).
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);
uniform float hit = 0.0;
uniform float game_time = 0.0;
uniform float grow = 1.0;
uniform float fade = 1.0;

varying vec3 dir;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Cell edges of a Voronoi pattern on the sphere: nearly straight lines that meet at points, like the
// cracks of glass. Returns the distance to the nearest edge and, in y, a random value for the cell
// (the nearer of the two sides), so the edges can show up one by one as cracks grows.
vec2 cell_edges(vec3 p) {
	vec3 base = floor(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			for (int k = -1; k <= 1; k++) {
				vec3 cell = base + vec3(float(i), float(j), float(k));
				float d = distance(p, cell + hash3(cell));
				if (d < d1) {
					d2 = d1;
					d1 = d;
					id = hash(cell);
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return vec2(d2 - d1, id);
}

void vertex() {
	dir = normalize(VERTEX);
	VERTEX *= grow;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	// Scales: thin lines on a lattice of longitude and latitude, drifting slowly round.
	float lon = atan(dir.z, dir.x) + game_time * 0.2;
	float lat = asin(clamp(dir.y, -1.0, 1.0));
	float lines = max(smoothstep(0.93, 1.0, abs(sin(lon * 6.0))), smoothstep(0.93, 1.0, abs(sin(lat * 8.0)))) * scale_lines;
	float shimmer = 0.5 + 0.5 * sin(dir.y * 9.0 - game_time * 2.0);
	// Cracks: the edges between the cells, each cell's edges showing once cracks passes its own value.
	vec2 edge = cell_edges(dir * crack_scale);
	float shown = step(edge.y, cracks * 1.1);
	float crack = (1.0 - smoothstep(0.0, crack_width + cracks * 0.03, edge.x)) * shown * (0.6 + 0.6 * cracks);
	// The spot a blow lit, and the ring running over the shell from it.
	float along = acos(clamp(dot(dir, normalize(hit_dir)), -1.0, 1.0));
	float spot = pow(max(dot(dir, normalize(hit_dir)), 0.0), 10.0) * hit;
	float ring = exp(-pow((along - (1.0 - hit) * 1.6) / 0.14, 2.0)) * hit * 0.8;
	float a = (body_alpha + rim * 0.7 + lines * 0.25 + shimmer * 0.04 + crack * 0.8 + spot * 1.2 + ring) * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(rim + crack + spot, 0.0, 1.0)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
