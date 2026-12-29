shader_type spatial;
// Draws one loose bit of fire, facing the camera (moved by sword_fx_particles.gdshader): a flame tongue, a
// spark, a puff of smoke or a lump of coal, told by INSTANCE_CUSTOM.w. The node's Y column is the way it
// points and its length, the X column's length its width. As a plain mesh (kind_of_mesh 4) it is the star that
// flashes at the blade, `mesh_age` its age.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/fire_sword.gdshaderinc"

uniform float base_size = 0.1;
uniform float kind_of_mesh = -1.0;
uniform float mesh_age = 0.0;

varying vec2 at;
varying flat vec3 bit;

void vertex() {
	bit = kind_of_mesh < 0.0 ? vec3(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.w) : vec3(0.37, mesh_age, kind_of_mesh);
	float kind = floor(bit.z + 0.5);
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	float wide = length(MODELVIEW_MATRIX[0].xyz) * base_size;
	vec2 way = MODELVIEW_MATRIX[1].xy;
	float l = length(way);
	vec2 along = vec2(0.0, 1.0);
	float tall = wide;
	if (kind == 0.0) {
		along = l > 0.0001 ? way / l : along;
		tall = wide * 1.7;
	} else if (kind == 1.0) {
		along = l > 0.0001 ? way / l : along;
		wide *= 0.28;
		tall = max(l, wide);
	} else if (kind == 2.0) {
		wide *= mix(1.6, 3.6, bit.y);
		tall = wide;
	} else if (kind == 3.0) {
		wide *= 0.8;
		tall = wide;
		float turn = bit.x * 6.28 + bit.y * 5.0;
		along = vec2(sin(turn), cos(turn));
	}
	at = UV * 2.0 - 1.0;
	at.y = -at.y;
	middle.xy += vec2(along.y, -along.x) * at.x * wide + along * at.y * tall;
	VERTEX = middle;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float kind = floor(bit.z + 0.5);
	float age = bit.y;
	float r = length(at);
	vec4 acc;
	if (kind == 0.0) {
		// A tongue: round below, a bent point above, eaten away as it ages.
		float bend = (texture(noise_tex, vec2(at.y * 0.12 - clock * 0.5, bit.x)).r - 0.5) * (at.y + 1.0) * 0.8;
		float narrow = mix(0.75, 0.08, smoothstep(-0.7, 1.0, at.y));
		float body = 1.0 - abs(at.x + bend) / narrow;
		body *= smoothstep(-1.0, -0.55, at.y) * smoothstep(0.0, 0.25, 1.0 - at.y);
		float eaten = texture(noise_tex, at * 0.18 + vec2(bit.x, -clock * 0.7)).b;
		float heat = body * 0.75 + 0.35 - age * 0.85 - eaten * 0.35;
		float a = smoothstep(0.0, 0.25, body - age * 0.6 - eaten * 0.35) * smoothstep(0.0, 0.12, age);
		acc = vec4(fire_ramp(heat) * a, a * 0.35);
	} else if (kind == 1.0) {
		float a = (1.0 - smoothstep(0.3, 1.0, length(at * vec2(1.0, 0.95)))) * (1.0 - smoothstep(0.6, 1.0, age));
		acc = vec4(fire_ramp(1.0 - age * 0.75) * a, a * 0.4);
	} else if (kind == 2.0) {
		float cloud = texture(noise_tex, at * 0.22 + bit.x).r;
		float a = clamp(1.0 - r, 0.0, 1.0) * mix(0.3, 1.2, cloud) * 0.32 * smoothstep(0.0, 0.2, age) * (1.0 - age);
		acc = vec4(mix(deep_color.rgb, soot_color.rgb, age) * a, a * 0.8);
	} else if (kind == 3.0) {
		float cut = texture(noise_tex, at * 0.2 + bit.x * 7.0).b;
		float solid = 1.0 - smoothstep(0.55, 0.65, r + (cut - 0.5) * 0.9);
		float glow = smoothstep(0.25, 0.6, r + (cut - 0.5) * 0.9);
		float a = solid * (1.0 - smoothstep(0.7, 1.0, age));
		acc = vec4(fire_ramp(glow * (1.0 - age * 0.7)) * a, a);
	} else {
		float grow = 1.0 - age;
		vec2 q = abs(at);
		float cross_rays = exp(-q.y * 60.0 / max(grow, 0.05)) * (1.0 - q.x) + exp(-q.x * 44.0 / max(grow, 0.05)) * (1.0 - q.y);
		float turn = atan(at.y, at.x) / 6.2831853;
		float rays = pow(texture(noise_tex, vec2(turn * 5.0, 0.4)).g, 3.0) * clamp(1.0 - r * 1.5, 0.0, 1.0);
		float glow = pow(clamp(1.0 - r, 0.0, 1.0), 3.0);
		float a = clamp((cross_rays + rays * 0.9 + glow) * grow, 0.0, 1.0) * step(r, 1.0);
		acc = vec4(mix(flame_color.rgb, core_color.rgb, clamp(a * 1.3, 0.0, 1.0)) * a, a * 0.3);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
