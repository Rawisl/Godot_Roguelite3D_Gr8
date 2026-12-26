shader_type spatial;
// Draws one loose bit of Ma Kiếm's effects, facing the camera (moved by sword_fx_particles.gdshader), told by
// INSTANCE_CUSTOM.w: a long needle of light, a spark, a puff of black smoke or a scrap of ink. The node's Y column is
// the way it points and its length, the X column's length its width. As a plain mesh (kind_of_mesh) it is the light
// at the raised blade (4) or the stroke that flashes over a struck enemy (5), `mesh_age` its age.
// With `thrown` no particles are needed: one mesh holds every bit a blast throws (UV2: its number and its kind), an instance is a
// blast (ally_pools.gd), and INSTANCE_CUSTOM tells how far it reaches, a number of its own and its age from 0 to 1.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/rampage_sword.gdshaderinc"

uniform float base_size = 0.1;
uniform float kind_of_mesh = -1.0;
uniform float mesh_age = 0.0;
uniform float mesh_turn = 0.0;
uniform bool thrown = false;

varying vec2 at;
varying flat vec3 bit;

// Where a bit of a blast is (xyz) and how big (w); way is where it flies, both from the middle of the blast.
vec4 flight(vec2 which, vec3 blast, out vec3 way) {
	vec4 pick = fract(which.x * vec4(0.618, 0.7549, 0.5698, 0.4142) + blast.y * vec4(1.0, 3.7, 5.3, 7.9));
	bool smoke = which.y == 2.0;
	vec3 out_way = vec3(cos(pick.x * 6.2831853), 0.0, sin(pick.x * 6.2831853));
	float reach = blast.x * mix(0.3, smoke ? 0.75 : 1.05, pick.y);
	float rise = mix(0.4, smoke ? 1.3 : 2.4, pick.z);
	float fall = smoke ? 0.0 : 2.6;
	// It shoots off and slows down.
	float gone = 1.0 - pow(1.0 - blast.z, 2.6);
	float pace = 2.6 * pow(1.0 - blast.z, 1.6);
	way = out_way * reach * pace + vec3(0.0, rise * pace - 2.0 * fall * blast.z, 0.0);
	return vec4(out_way * reach * gone + vec3(0.0, 0.5 + rise * gone - fall * blast.z * blast.z, 0.0), mix(0.8, 1.5, pick.w));
}

void vertex() {
	bit = kind_of_mesh < 0.0 ? vec3(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.w) : vec3(mesh_turn, mesh_age, kind_of_mesh);
	float kind = floor(bit.z + 0.5);
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	float wide = length(MODELVIEW_MATRIX[0].xyz) * base_size;
	vec2 way = MODELVIEW_MATRIX[1].xy;
	if (thrown) {
		vec3 flies;
		vec4 bit_at = flight(UV2, INSTANCE_CUSTOM.xyz, flies);
		bit = vec3(fract(UV2.x * 0.37 + INSTANCE_CUSTOM.y), INSTANCE_CUSTOM.z, UV2.y);
		kind = UV2.y;
		middle = (MODELVIEW_MATRIX * vec4(bit_at.xyz, 1.0)).xyz;
		wide = bit_at.w * base_size;
		way = (MODELVIEW_MATRIX * vec4(flies, 0.0)).xy * 0.05;
	}
	float l = length(way);
	vec2 along = l > 0.0001 ? way / l : vec2(0.0, 1.0);
	float tall = wide;
	if (kind == 0.0) {
		tall = wide * 3.2;
		wide *= 0.24;
	} else if (kind == 1.0) {
		wide *= 0.24;
		tall = max(l, wide);
	} else if (kind == 2.0) {
		wide *= mix(1.5, 3.8, bit.y);
		tall = wide;
		along = vec2(0.0, 1.0);
		// Nearer to the camera, so the ground does not cut the puff off in a straight line.
		middle.z += wide * 0.8;
	} else {
		float turn = kind == 3.0 ? bit.x * 6.28 + bit.y * 4.0 : bit.x * 6.28;
		along = kind == 4.0 ? vec2(0.0, 1.0) : vec2(sin(turn), cos(turn));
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
	vec4 acc = vec4(0.0);
	if (kind == 0.0) {
		float body = 1.0 - abs(at.x) / max(0.9 * (1.0 - at.y * at.y), 0.001);
		float a = clamp(body * 2.0, 0.0, 1.0) * (1.0 - smoothstep(0.5, 1.0, age));
		acc = vec4(mint_ramp(0.55 + body * 0.5 - age * 0.4) * a, a * 0.5);
	} else if (kind == 1.0) {
		float a = (1.0 - smoothstep(0.3, 1.0, r)) * (1.0 - smoothstep(0.6, 1.0, age));
		acc = vec4(mint_ramp(1.0 - age * 0.6) * a, a * 0.4);
	} else if (kind == 2.0) {
		float cloud = texture(noise_tex, at * 0.2 + bit.x).r;
		float a = smoothstep(0.0, 0.7, clamp(1.0 - r, 0.0, 1.0) * mix(0.35, 1.35, cloud) - age * 0.25)
				* smoothstep(0.0, 0.15, age) * (1.0 - age) * 0.8;
		acc = under_ink(acc, a);
	} else if (kind == 3.0) {
		float cut = texture(noise_tex, vec2(at.x * 0.3, at.y * 0.09) + bit.x * 7.0).b;
		float solid = 1.0 - smoothstep(0.5, 0.62, length(at * vec2(2.4, 1.0)) + (cut - 0.5) * 1.1);
		acc = under_ink(acc, solid * (1.0 - smoothstep(0.55, 1.0, age)) * 0.92);
	} else if (kind == 4.0) {
		float grow = 1.0 - age;
		vec2 q = abs(at);
		float cross_rays = exp(-q.y * 55.0 / max(grow, 0.05)) * (1.0 - q.x) + exp(-q.x * 55.0 / max(grow, 0.05)) * (1.0 - q.y);
		float ring = exp(-abs(r - mix(0.85, 0.12, age)) * 16.0) * texture(noise_tex, vec2(atan(at.y, at.x) * 0.48, age * 0.4)).g;
		float a = clamp((cross_rays + pow(clamp(1.0 - r, 0.0, 1.0), 3.0)) * grow, 0.0, 1.0) * step(r, 1.0);
		acc = under_ink(acc, clamp(ring * 1.6, 0.0, 0.85) * smoothstep(0.0, 0.2, age) * step(r, 1.0));
		acc += vec4(mint_ramp(0.45 + a * 0.6) * a, a * 0.3);
	} else {
		// One short stroke across the place that was struck: light in the middle of ink.
		float hair = texture(noise_tex, vec2(at.y * 0.12 + bit.x, at.x * 0.9)).g;
		float body = 1.0 - abs(at.x + at.y * at.y * 0.18) / max(0.3 * (1.0 - at.y * at.y), 0.001);
		float ink = smoothstep(0.0, 0.2, body + (hair - 0.5) * 0.9) * (1.0 - smoothstep(0.55, 1.0, age));
		float light = smoothstep(0.35, 0.9, body) * (1.0 - smoothstep(0.2, 0.75, age));
		acc = under_ink(acc, ink * 0.9);
		acc = vec4(mint_ramp(0.5 + light * 0.6) * light, light) + acc * (1.0 - light);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
