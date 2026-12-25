shader_type spatial;
// Blood on the ground (BloodPuddle), lit by the lights of the field like the ground itself: it lands as a splash, runs
// together, lies there wet, dries from the edge in and is gone.
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never, specular_schlick_ggx;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform sampler2D frames : filter_linear_mipmap, repeat_disable;
uniform float strength : hint_range(0.0, 1.0) = 0.9;
// Set by the script: how far it has run out, how far it has dried, and a number of its own.
uniform float spread = 1.0;
uniform float dried = 0.0;
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec4 flow = flowing(p * 0.42 + seed * 3.1, vec2(0.0));
	// A pool with an edge that follows the unevenness of the ground, and the strings of the splash round it.
	float pool = 0.62 * spread + (flow.z - 0.5) * 0.62 - r;
	vec4 thrown = texture(frames, (clamp(p / (0.35 + 0.72 * spread) * 0.5 + 0.5, 0.0, 1.0) + vec2(mod(floor(seed * 7.0), 3.0), 2.0)) / 4.0);
	float height = max(smoothstep(0.0, 0.16, pool), thrown.a * 0.75);
	float eaten = smoothstep(dried * 1.3 - 0.3, dried * 1.3, flow.z * 0.75 + (1.0 - r) * 0.4);
	height *= eaten;
	// It stands up at its edge before it goes over to the ground.
	vec2 rim = (p / max(r, 0.001)) * (1.0 - smoothstep(0.0, 0.16, pool)) * step(0.0, pool);
	vec3 n = normalize(vec3(rim.x * 0.9 + flow.x * 0.55 * rough_flow, 1.0, rim.y * 0.9 + flow.y * 0.55 * rough_flow));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(glow_color.rgb * 0.34, ink_color.rgb * 0.7, clamp(dried * 0.7 + (1.0 - flow.z) * 0.5, 0.0, 1.0));
	ROUGHNESS = mix(0.16, 0.7, dried);
	SPECULAR = 0.7 * (1.0 - dried * 0.7);
	EMISSION = glow_color.rgb * 0.05 * (1.0 - dried);
	ALPHA = smoothstep(0.05, 0.35, height) * strength;
}
