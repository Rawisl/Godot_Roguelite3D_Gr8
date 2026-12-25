shader_type spatial;
// One ring of blood that runs out over the ground (BloodWave): a swell of thick liquid with strings dragged along behind it,
// broken where it is thin. What kind it is lies in the material. Laid on a plane a little wider than its reach.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
// Shares of its reach.
uniform float thick : hint_range(0.01, 0.5) = 0.08;
// How far tongues of it run ahead, how much of it is signs, and mist.
uniform float tongues : hint_range(0.0, 0.5) = 0.06;
uniform float signs = 0.0;
uniform float mist : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 0.95;
// Set by the script: how far out it is, and what is left of it.
uniform float front = 0.5;
uniform float left = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 out_way = p / max(r, 0.001);
	// Drawn out along the way it runs.
	vec4 drawn = texture(flow_map, out_way * 0.9 + seed + r * 0.16);
	vec4 flow = flowing(p * 0.9 + seed, -out_way * front * 0.25);
	float edge = front + (drawn.b - 0.6) * tongues * 2.2 + (flow.z - 0.5) * thick * 0.8;
	float behind = edge - r;
	float wide = thick * (0.35 + 1.1 * drawn.b) * (1.0 + mist * 3.0) * mix(0.45, 1.0, left);
	float across = behind / wide;
	float swell = smoothstep(0.0, 0.16, across) * (1.0 - smoothstep(0.55, 1.0, across));
	// Thin places tear open as it goes.
	swell *= smoothstep(0.0, 0.22, drawn.b + flow.z * 0.5 - (1.0 - left) * 1.1);
	float drag = smoothstep(0.25, 0.75, drawn.a + flow.w * 0.35) * smoothstep(0.0, 0.03, behind) * (1.0 - smoothstep(wide, wide * 3.6, behind)) * left;
	float written = 0.0;
	if (signs > 0.5) {
		float turn = atan(p.y, p.x) / 6.28318 + 0.5;
		float cell = turn * signs;
		vec2 q = vec2((fract(cell) - 0.5) * 2.6, (behind - thick * 1.7) / (thick * 0.9));
		float own = floor(cell);
		float bar = min(abs(q.x - 0.5 + hash(vec2(own, 2.0))), abs(q.y - q.x * (hash(vec2(own, 5.0)) * 2.0 - 1.0)));
		written = (1.0 - smoothstep(0.1, 0.26, bar + (flow.z - 0.5) * 0.12)) * step(abs(q.x), 0.9) * step(abs(q.y), 0.9);
	}
	// Steep in front, flat behind.
	vec2 lean = out_way * mix(1.3, -0.7, clamp(across, 0.0, 1.0)) * swell + flow.xy * 0.9 * rough_flow;
	vec3 n = normalize((VIEW_MATRIX * vec4(lean.x, 1.0, lean.y, 0.0)).xyz);
	vec3 color = wet(glow_color.rgb * 0.85, ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	color = mix(color, glow_color.rgb, written * 0.7);
	if (mist > 0.5) {
		float cloud = flow.z * drawn.b * 1.7;
		ALBEDO = mix(ink_color.rgb, glow_color.rgb * 0.6, cloud);
		ALPHA = smoothstep(0.0, 1.0, swell * cloud) * strength * left * (1.0 - smoothstep(0.85, 1.0, r));
	} else {
		ALBEDO = color;
		ALPHA = clamp(max(max(swell, drag * 0.85), written), 0.0, 1.0) * strength * smoothstep(0.0, 0.25, left) * (1.0 - smoothstep(0.94, 1.0, r));
	}
}
