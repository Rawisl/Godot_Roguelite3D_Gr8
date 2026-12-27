shader_type spatial;
// Draws one loose bit of the lightning sword, facing the camera (moved by sword_fx_particles.gdshader), told by
// INSTANCE_CUSTOM.w: 0 a short crack of lightning, 1 a spark, 2 a violet haze, 3 a drifting dot of light. The
// node's Y column is the way it points and its length, the X column's length its width.
// As a plain mesh (kind_of_mesh), `mesh_age` its age: 4 the flash at the raised blade, a white star that shrinks
// into small forks; 5 the smaller one where the sword hits.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform float base_size = 0.1;
uniform float kind_of_mesh = -1.0;
uniform float mesh_age = 0.0;
uniform float mesh_turn = 0.0;

varying vec2 at;
varying flat vec3 bit;

void vertex() {
	bit = kind_of_mesh < 0.0 ? vec3(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.w) : vec3(mesh_turn, mesh_age, kind_of_mesh);
	float kind = floor(bit.z + 0.5);
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	float wide = length(MODELVIEW_MATRIX[0].xyz) * base_size;
	vec2 way = MODELVIEW_MATRIX[1].xy;
	float l = length(way);
	vec2 along = vec2(0.0, 1.0);
	float tall = wide;
	if (kind == 0.0) {
		float turn = bit.x * 6.28;
		along = vec2(sin(turn), cos(turn));
		tall = wide * mix(1.8, 3.4, fract(bit.x * 7.0));
	} else if (kind == 1.0) {
		along = l > 0.0001 ? way / l : along;
		wide *= 0.2;
		tall = max(l, wide);
	} else if (kind == 2.0) {
		wide *= mix(2.5, 5.0, bit.y);
		tall = wide;
	} else if (kind == 3.0) {
		wide *= mix(0.3, 0.6, fract(bit.x * 7.0));
		tall = wide;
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
	float jump = floor(clock * jumps) + bit.x * 31.0;
	vec4 acc;
	if (kind == 0.0) {
		float bent = stray(at.y * 1.4, bit.x * 13.0, jump) * 0.9 * (1.0 - at.y * at.y);
		float on = step(age, 0.75) * step(0.25, fract(jump * 0.37 + bit.x * 3.0));
		acc = bolt(abs(at.x - bent), 0.16 * (1.0 - at.y * at.y), 0.2) * on * smoothstep(1.0, 0.75, abs(at.x)) * (1.0 - at.y * at.y);
	} else if (kind == 1.0) {
		float a = (1.0 - smoothstep(0.3, 1.0, r)) * (1.0 - smoothstep(0.55, 1.0, age));
		acc = vec4(mix(bolt_color.rgb, core_color.rgb * core_gain, a * (1.0 - age)) * a, a * 0.5);
	} else if (kind == 2.0) {
		float cloud = texture(noise_tex, at * 0.2 + bit.x * 3.0).r;
		float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.5) * mix(0.3, 1.0, cloud) * 0.3 * smoothstep(0.0, 0.1, age) * (1.0 - age);
		acc = vec4(mix(deep_color.rgb, rim_color.rgb, cloud) * a, a * 0.7);
	} else if (kind == 3.0) {
		float blink = 0.5 + 0.5 * sin(clock * 18.0 + bit.x * 60.0);
		float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.2) * (1.0 - smoothstep(0.6, 1.0, age)) * mix(0.55, 1.0, blink);
		a = clamp(a * 1.8, 0.0, 1.0);
		acc = vec4(mix(rim_color.rgb, core_color.rgb * 1.3, smoothstep(0.55, 1.0, a)) * a, a * 0.75);
	} else {
		// Forks out of a white heart: each has its own way and length, and they jump.
		float grow = 1.0 - age;
		float count = kind > 4.5 ? 7.0 : 6.0;
		float turn = atan(at.y, at.x) / 6.2831853 + bit.x;
		float cell = mod(floor(turn * count), count);
		float own = texture(noise_tex, vec2(cell * 0.171 + bit.x, 0.23 + jump * 0.09)).b;
		float bend = stray(r * 2.2, cell * 1.7 + bit.x * 5.0, jump) * 0.42 * r;
		float off = (fract(turn * count) - 0.5) / count * 6.2831853 * r + bend;
		float long = mix(0.45, 1.0, own) * mix(0.55, 1.0, smoothstep(0.0, 0.3, age));
		float tip = clamp(1.0 - r / long, 0.0, 1.0);
		acc = bolt(abs(off), 0.05 * tip * mix(1.0, 0.35, age), 0.07 * tip) * step(0.001, tip) * smoothstep(0.0, 0.3, grow);
		float heart = pow(clamp(1.0 - r / mix(0.55, 0.2, age), 0.0, 1.0), 1.5) * grow;
		float cross_rays = kind > 4.5 ? 0.0 : (exp(-abs(at.y) * 55.0) * (1.0 - abs(at.x)) + exp(-abs(at.x) * 42.0) * (1.0 - abs(at.y))) * grow * grow;
		heart = clamp(heart * 1.6 + cross_rays, 0.0, 1.0);
		acc = over(vec4(mix(rim_color.rgb, core_color.rgb * core_gain, heart) * heart, heart * 0.8), acc);
		acc *= step(r, 1.0);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
