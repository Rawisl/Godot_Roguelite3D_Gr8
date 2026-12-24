shader_type spatial;
// A stream of power wound out of three strands (DemonBeam with AbyssShapes.strands()): they twist round each other from
// `start` to `end`, with beads of light carried along them. Same values as demon_beam.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
// Turns a metre, how far the strands stand apart against the width, and how thick each is.
uniform float twist = 0.32;
uniform float apart = 1.3;
uniform float strand_width : hint_range(0.05, 1.5) = 0.6;
uniform float beads_per_metre = 0.55;
uniform float strength : hint_range(0.0, 3.0) = 1.2;
// Set by the script, in metres of the world.
uniform vec3 start = vec3(0.0);
uniform vec3 end = vec3(0.0, 0.0, 1.0);
uniform float width = 0.5;
uniform float flow = 0.0;
uniform float sag = 0.0;

varying float along;
varying float strand;

void vertex() {
	vec3 way = end - start;
	float far = max(length(way), 0.01);
	way /= far;
	along = UV.x * far;
	strand = UV2.x;
	vec3 right = normalize(cross(way, abs(way.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(right, way);
	float angle = 6.2831853 * (strand + along * twist) - flow * 1.6;
	// Wide in the middle, drawn into one point at both ends.
	float open = sin(3.14159 * pow(UV.x, 0.7)) * apart * width * (1.0 + 0.25 * sin(along * 1.7 - flow * 2.0 + strand * 9.0));
	vec3 at = mix(start, end, UV.x) + (right * cos(angle) + up * sin(angle)) * open;
	at.y -= sin(UV.x * 3.14159) * sag;
	vec3 side = normalize(cross(way, normalize(CAMERA_POSITION_WORLD - at)) + vec3(0.0001));
	float bead = pow(0.5 + 0.5 * sin(6.2831853 * (along * beads_per_metre + strand * 0.77) - flow * 2.6), 10.0);
	VERTEX = at + side * (UV.y - 0.5) * width * strand_width * (0.7 + bead * 1.5);
}

void fragment() {
	float off = abs(UV.y - 0.5) * 2.0;
	float bead = pow(0.5 + 0.5 * sin(6.2831853 * (along * beads_per_metre + strand * 0.77) - flow * 2.6), 10.0);
	float body = 1.0 - off;
	float ends = smoothstep(0.0, 0.05, UV.x);
	ALBEDO = (glow_color.rgb * body * (0.9 + bead) + core_color.rgb * (pow(body, 4.0) * 0.55 + bead * body * body)) * strength * ends * step(0.001, width);
}
