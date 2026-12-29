shader_type spatial;
// Draws one loose bit of the ice sword, facing the camera (moved by sword_fx_particles.gdshader), told by
// INSTANCE_CUSTOM.w: 0 a needle of ice, 1 a glittering dot, 2 a puff of cold mist, 3 a tumbling shard. The
// node's Y column is the way it points and its length, the X column's length its width.
// As a plain mesh (kind_of_mesh), `mesh_age` its age: 4 the wind that is drawn in to the raised blade, dark blue
// arcs that wind into a white point; 5 the flash of ice breaking where the sword hits.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/frost_sword.gdshaderinc"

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
		along = l > 0.0001 ? way / l : along;
		tall = wide * mix(1.4, 2.8, bit.x);
		wide *= 0.36;
	} else if (kind == 1.0) {
		wide *= mix(0.22, 0.5, fract(bit.x * 7.0));
		tall = wide;
	} else if (kind == 2.0) {
		wide *= mix(2.0, 5.0, bit.y);
		tall = wide;
	} else if (kind == 3.0) {
		wide *= mix(0.3, 0.8, fract(bit.x * 5.0));
		tall = wide * mix(1.4, 2.3, fract(bit.x * 17.0));
		float turn = bit.x * 6.28 + bit.y * mix(-9.0, 9.0, fract(bit.x * 11.0));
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
	if (kind == 0.0 || kind == 3.0) {
		// A splinter with two faces, one in the light and one in the dark, and bright rims.
		float skew = (fract(bit.x * 13.0) - 0.5) * 0.7;
		float ridge = at.x - skew * (1.0 - abs(at.y));
		float outline = 1.0 - abs(at.x) - abs(at.y);
		float solid = smoothstep(0.0, 0.08, outline) * (1.0 - smoothstep(0.7, 1.0, age));
		float face = ridge > 0.0 ? 0.62 : 0.24;
		float rim = 1.0 - smoothstep(0.0, 0.2, outline);
		float line = 1.0 - smoothstep(0.0, 0.1, abs(ridge));
		// It catches the light as it turns.
		float glint = pow(0.5 + 0.5 * sin(age * 22.0 + bit.x * 40.0), 6.0) * 0.5;
		acc = vec4(ice_ramp(clamp(face + rim * 0.5 + line * 0.35 + glint, 0.0, 1.0)) * solid, solid * 0.85);
	} else if (kind == 1.0) {
		float twinkle = 0.55 + 0.45 * sin(clock * mix(9.0, 21.0, bit.x) + bit.x * 50.0);
		float dot_a = pow(clamp(1.0 - r, 0.0, 1.0), 1.3) * smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.55, 1.0, age)) * twinkle;
		dot_a = clamp(dot_a * 1.8, 0.0, 1.0);
		acc = vec4(ice_ramp(0.6 + dot_a * 0.5) * dot_a, dot_a * 0.7);
	} else if (kind == 2.0) {
		float cloud = texture(noise_tex, at * 0.2 + bit.x * 3.0 + vec2(0.0, clock * 0.03)).r;
		float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.4) * smoothstep(0.15, 0.85, cloud) * smoothstep(0.0, 0.18, age) * (1.0 - age) * 0.5;
		acc = vec4(mix(ice_color.rgb, mist_color.rgb, cloud) * a, a * 0.7);
	} else if (kind == 4.0) {
		// Arcs on a spiral that runs inward and tightens to the point.
		float turn = atan(at.y, at.x) / 6.2831853;
		float reach = mix(1.0, 0.18, age * age);
		float spiral = fract(turn * 3.0 + log(max(r, 0.02)) * 1.1 - age * 2.6);
		float torn = texture(noise_tex, vec2(turn * 2.0 - age * 0.8, r * 0.9)).r;
		float arc = smoothstep(0.55, 0.9, spiral) * (1.0 - smoothstep(0.94, 1.0, spiral)) * smoothstep(0.3, 0.65, torn);
		float ring = smoothstep(0.02, 0.12, r) * (1.0 - smoothstep(reach * 0.75, reach, r));
		float arcs = arc * ring * smoothstep(0.0, 0.2, age) * (1.0 - smoothstep(0.88, 1.0, age));
		float point = pow(clamp(1.0 - r / mix(0.12, 0.42, age), 0.0, 1.0), 2.2) * smoothstep(0.1, 0.8, age) * (1.0 - smoothstep(0.93, 1.0, age));
		acc = vec4(ice_ramp(mix(0.55, 0.12, smoothstep(0.1, 0.8, r))) * arcs, arcs * 0.75);
		acc = vec4(ice_ramp(0.35 + point) * point, point * 0.8) + acc * (1.0 - point * 0.8);
	} else {
		// Pointed splinters of light out of the middle, each with a length of its own.
		float grow = 1.0 - age;
		float turn = atan(at.y, at.x) / 6.2831853 + bit.x;
		float cell = turn * 11.0;
		float own = texture(noise_tex, vec2(mod(floor(cell), 11.0) * 0.137 + bit.x, 0.31)).b;
		float ray = 1.0 - abs(fract(cell) - 0.5) * 2.0;
		float long = mix(0.25, 1.0, own) * mix(0.5, 1.0, smoothstep(0.0, 0.35, age));
		float a = smoothstep(0.0, 0.3, ray - r / long) * smoothstep(0.0, 0.35, grow);
		float core = pow(clamp(1.0 - r * 2.2, 0.0, 1.0), 1.6) * grow;
		a = clamp(a + core, 0.0, 1.0);
		acc = vec4(ice_ramp(clamp(1.0 - r * 0.75 + core - age * 0.3, 0.2, 1.0)) * a, a * 0.75);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
