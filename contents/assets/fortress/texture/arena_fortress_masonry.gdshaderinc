// The stone of the fortress. arena_fortress_masonry.gdshader draws it solid; arena_fortress_masonry_fading.gdshader
// defines MASONRY_FADES and takes over while a wall fades (DitherFade.FADING_SHADER_META).
#include "res://art/shaders/fortress_wear.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.53, 0.515, 0.465, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.29, 0.286, 0.262, 1.0);
uniform vec2 block_size = vec2(1.02, 0.48);
#ifdef MASONRY_FADES
// Độ đặc của tường khi nó che chỉ huy hoặc quân địch: OcclusionManager chỉnh qua DitherFade.
// Dither Bayer 8x8 giống toon_dither.gdshader (discard, không alpha blend).
uniform float dither_alpha : hint_range(0.0, 1.0) = 1.0;

const float BAYER_8X8[64] = float[](
	0.0, 32.0, 8.0, 40.0, 2.0, 34.0, 10.0, 42.0,
	48.0, 16.0, 56.0, 24.0, 50.0, 18.0, 58.0, 26.0,
	12.0, 44.0, 4.0, 36.0, 14.0, 46.0, 6.0, 38.0,
	60.0, 28.0, 52.0, 20.0, 62.0, 30.0, 54.0, 22.0,
	3.0, 35.0, 11.0, 43.0, 1.0, 33.0, 9.0, 41.0,
	51.0, 19.0, 59.0, 27.0, 49.0, 17.0, 57.0, 25.0,
	15.0, 47.0, 7.0, 39.0, 13.0, 45.0, 5.0, 37.0,
	63.0, 31.0, 55.0, 23.0, 61.0, 29.0, 53.0, 21.0);
#endif

varying vec3 world_position;
varying vec3 world_normal;

float cell_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
	wear_position = world_position;
	wear_normal = world_normal;
}

void fragment() {
#ifdef MASONRY_FADES
	if (dither_alpha < 1.0) {
		ivec2 dither_cell = ivec2(FRAGCOORD.xy) % 8;
		if (dither_alpha <= (BAYER_8X8[dither_cell.y * 8 + dither_cell.x] + 0.5) / 64.0) {
			discard;
		}
	}
#endif
	vec3 face = abs(normalize(world_normal));
	vec2 planar = face.x > face.z ? world_position.zy : world_position.xy;
	planar = face.y > 0.71 ? world_position.xz : planar;
	vec2 course = planar / block_size;
	course.x += mod(floor(course.y), 2.0) * 0.5;

	vec2 cell = floor(course);
	vec2 edge = 0.5 - abs(fract(course) - 0.5);
	float joint_distance = min(edge.x * 1.45, edge.y);
	float block = smoothstep(0.027, 0.067, joint_distance);
	float tooled_edge = 1.0 - smoothstep(0.045, 0.13, joint_distance);
	float grain = cell_hash(floor(planar * 18.0));
	float block_tone = 0.84 + cell_hash(cell) * 0.25;

	vec3 ashlar = stone_color.rgb * (block_tone + grain * 0.035 - tooled_edge * 0.09);
	ALBEDO = mix(mortar_color.rgb, ashlar, block);
	if (shows_wear && fortress_wear > 0.0) {
		ALBEDO = wear_surface(ALBEDO, wear_position, wear_normal);
	}
	ROUGHNESS = 1.0;
}
