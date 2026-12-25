shader_type spatial;
// Threads of force drawn into a point or let out of it (DragonStreams), each bent round the point as it goes. One
// MultiMesh of strips turned to the camera. INSTANCE_CUSTOM: x its place in the round, y how long a thread it is, z which
// way it winds. The turn of an instance is where its thread comes from: its own +Y.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.78, 0.44, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform float width = 0.16;
// Radians a thread winds round the point on its way.
uniform float wound = 1.4;
// Set by the script: metres it comes from, 1 inward or -1 outward, rounds run, how strong it is.
uniform float radius = 3.0;
uniform float inward = 1.0;
uniform float clock = 0.0;
uniform float power = 1.0;

varying float tail;
varying float lit;

vec3 place(vec3 way, vec3 round_it, float s, float turned) {
	// s: 1 far out, 0 at the point.
	float a = turned * wound * s;
	return (way * cos(a) + cross(round_it, way) * sin(a)) * radius * s;
}

void vertex() {
	float t = fract(clock + INSTANCE_CUSTOM.x);
	tail = UV.x;
	float long = INSTANCE_CUSTOM.y;
	float head = inward > 0.0 ? 1.0 - t * (1.0 + long) : t * (1.0 + long);
	float s = clamp(head + inward * tail * long, 0.0, 1.0);
	vec3 way = vec3(0.0, 1.0, 0.0);
	vec3 round_it = vec3(1.0, 0.0, 0.0);
	vec3 at = place(way, round_it, s, INSTANCE_CUSTOM.z);
	vec3 next = place(way, round_it, clamp(s + 0.03, 0.0, 1.05), INSTANCE_CUSTOM.z);
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 side = normalize(cross(next - at + vec3(0.0001), eye - at));
	lit = smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.85, 1.0, t)) * power;
	VERTEX = at + side * (UV.y - 0.5) * width * (1.0 - tail) * smoothstep(-0.02, 0.18, tail) * lit;
}

void fragment() {
	float edge = abs(UV.y - 0.5) * 2.0;
	ALBEDO = mix(core_color.rgb, glow_color.rgb * 1.2, max(tail * 1.4, edge));
	ALPHA = clamp(lit * (1.0 - tail * tail) * (1.0 - smoothstep(0.7, 1.0, edge)), 0.0, 1.0);
}
