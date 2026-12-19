shader_type spatial;
// The Necromancer's low-poly things: rocks, shards, stars, spikes and particle chunks. Flat
// facets in three toon steps from one fixed light, unshaded, so no lit or shadowed version of it
// has to compile. Opaque: it shrinks or dithers away instead of blending.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 color_light : source_color = vec4(0.72, 0.58, 0.98, 1.0);
uniform vec4 color_mid : source_color = vec4(0.42, 0.2, 0.72, 1.0);
uniform vec4 color_dark : source_color = vec4(0.16, 0.06, 0.28, 1.0);
uniform vec4 crack_color : source_color = vec4(0.85, 0.65, 1.0, 1.0);
// 0: no glowing cracks.
uniform float cracks : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 flat_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(flat_normal, 0.0)).xyz);
	// The screen derivatives point the other way on some drivers: keep the side facing us.
	if (dot(flat_normal, VIEW) < 0.0) {
		world_normal = -world_normal;
	}
	float light = dot(world_normal, normalize(vec3(0.35, 0.85, 0.4)));
	vec3 color = mix(color_dark.rgb, color_mid.rgb, step(0.05, light));
	color = mix(color, color_light.rgb, step(0.62, light));
	if (cracks > 0.0) {
		float wave = sin(local_pos.x * 9.0 + sin(local_pos.y * 7.0) * 2.0)
				+ sin(local_pos.y * 11.0 + sin(local_pos.z * 8.0) * 2.0)
				+ sin(local_pos.z * 10.0 + sin(local_pos.x * 6.0) * 2.0);
		color = mix(color, crack_color.rgb, step(abs(wave), 0.35 * cracks));
	}
	ALBEDO = color * COLOR.rgb;
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (fade < dither) {
		discard;
	}
}
