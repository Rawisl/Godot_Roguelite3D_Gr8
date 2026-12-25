shader_type spatial;
// A living thread of blood between two points of the world (DemonBeam with BloodShapes.thread()): one thick cord that
// swells where blood is carried along it, and two thin ones wound loosely round it. tension 0 lets it hang, 1 pulls it
// straight, thick and trembling. It is lit as a round, wet thing.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float sag_metres = 0.55;
uniform float bead_gap = 2.1;
uniform float twist = 0.3;
uniform float thin : hint_range(0.05, 1.0) = 0.24;
// Set by the script, in metres of the world.
uniform vec3 start = vec3(0.0);
uniform vec3 end = vec3(0.0, 0.0, 1.0);
uniform float width = 0.3;
uniform float flow = 0.0;
uniform float tension = 0.0;

varying float along;
varying float strand;
varying float bead;

void vertex() {
	vec3 way = end - start;
	float far = max(length(way), 0.01);
	way /= far;
	along = UV.x * far;
	strand = UV2.x;
	vec3 right = normalize(cross(way, abs(way.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(right, way);
	float open = sin(UV.x * 3.14159);
	vec3 at = mix(start, end, UV.x);
	at.y -= open * sag_metres * (1.0 - tension) * min(far * 0.2, 1.0);
	// It crawls like something alive; pulled tight it trembles.
	at += right * open * (sin(along * 1.3 - flow * 0.9) * 0.2 * (1.0 - tension) + sin(along * 7.0 + flow * 9.0) * 0.05 * tension);
	at += up * open * sin(along * 0.9 + flow * 0.6) * 0.14 * (1.0 - tension);
	bead = pow(0.5 + 0.5 * cos(6.2831853 * (along - flow) / bead_gap), 3.0);
	// Lumps in it, never the same twice.
	float lump = textureLod(flow_map, vec2(along * 0.11 - flow * 0.05, strand * 0.37 + 0.2), 1.0).b;
	float thick = (0.35 + lump * 0.85 + bead * 0.55 + tension * 0.3) * mix(0.4, 1.0, smoothstep(0.0, 0.12, open));
	if (strand > 0.5) {
		float angle = 6.2831853 * (along * twist + strand * 0.5) - flow * 1.4;
		at += (right * cos(angle) + up * sin(angle)) * open * width * mix(2.1, 1.0, tension) * (0.5 + lump);
		thick = thin * (0.5 + lump);
	}
	vec3 side = normalize(cross(way, normalize(CAMERA_POSITION_WORLD - at)) + vec3(0.0001));
	VERTEX = at + side * (UV.y - 0.5) * width * thick;
}

void fragment() {
	float across = (UV.y - 0.5) * 2.0;
	vec4 skin = texture(flow_map, vec2(along * 0.16 - flow * 0.12, UV.y * 0.35 + strand * 0.31));
	float body = 1.0 - smoothstep(0.72, 0.98, abs(across) + (1.0 - skin.b) * 0.3);
	// It is thin between the lumps, and there it tears when it is pulled.
	vec3 n = tube(across, vec2(dFdx(UV.y), dFdy(UV.y)));
	n = normalize(n + vec3((skin.rg - 0.5) * 1.8 * rough_flow, 0.0));
	vec3 color = wet(glow_color.rgb * mix(0.62, 0.95, max(bead, tension * 0.7)), ink_color.rgb, core_color.rgb, n, vec3(0.0, 0.0, 1.0), normalize(vec3(0.3, 0.75, 0.6)));
	// Light inside the clots that are on their way.
	color += glow_color.rgb * bead * (1.0 - across * across) * 0.5 + core_color.rgb * skin.a * bead * 0.25 * step(strand, 0.5);
	ALBEDO = color;
	ALPHA = body * step(0.001, width);
}
