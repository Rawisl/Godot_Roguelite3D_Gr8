shader_type spatial;
// A thread between two points of the world (DemonBeam), turned to the camera, light running from start to end.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script, in metres of the world.
uniform vec3 start = vec3(0.0);
uniform vec3 end = vec3(0.0, 0.0, 1.0);
uniform float width = 0.34;
uniform float flow = 0.0;
// Metres it sags in the middle, and from one pulse of light to the next.
uniform float sag = 0.25;
uniform float pulse_gap = 1.6;

varying float along;

void vertex() {
	float share = UV.x;
	vec3 at = mix(start, end, share);
	at.y -= sin(share * 3.14159) * sag;
	vec3 way = end - start;
	along = share * length(way);
	vec3 side = cross(length(way) > 0.01 ? normalize(way) : vec3(0.0, 0.0, 1.0), normalize(CAMERA_POSITION_WORLD - at));
	VERTEX = at + normalize(side + vec3(0.0001)) * (UV.y - 0.5) * width;
}

void fragment() {
	float off = abs(UV.y - 0.5) * 2.0;
	float wave = 0.1 * sin(along * 5.0 - flow * 3.0);
	float body = 1.0 - smoothstep(0.55 + wave, 0.75 + wave, off);
	float rim = 1.0 - smoothstep(0.8, 1.0, off);
	float pulse = smoothstep(0.55, 0.95, fract((along - flow) / pulse_gap));
	float hot = (1.0 - smoothstep(0.1, 0.45, off)) * mix(0.25, 1.0, pulse);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, body);
	ALBEDO = mix(color, core_color.rgb, hot);
	ALPHA = max(rim * 0.6, body);
}
