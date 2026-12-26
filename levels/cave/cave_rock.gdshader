shader_type spatial;
render_mode specular_disabled;

// Every walkable rock of the underground map: the sealing rings, the camp's pillar, the tower
// columns and the demon shelf. Tops carry a worn trail; cliff faces show strata and sink into the
// blue dark. Patterns follow the mesh (so they turn with a ring), light follows the world.

uniform vec4 rock_dark : source_color = vec4(0.066, 0.085, 0.11, 1.0);
uniform vec4 rock_light : source_color = vec4(0.18, 0.219, 0.275, 1.0);
uniform vec4 trail : source_color = vec4(0.3, 0.31, 0.365, 1.0);
uniform vec4 vein : source_color = vec4(0.17, 0.504, 0.95, 1.0);
uniform vec4 seal : source_color = vec4(1.0, 0.62, 0.2, 1.0);
// Light thrown up the cliffs by what lies below them.
uniform vec4 under_light : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Radii the worn trail runs between, round the mesh's own origin; an outer radius of 0 is a disc.
uniform vec2 trail_band = vec2(0.0, 0.0);
// A straight trampled road along x: from, to, half width; a width of 0 is none.
uniform vec3 trail_road = vec3(0.0, 0.0, 0.0);
// Radius of a carved seal line, 0 for none.
uniform float seal_radius = 0.0;
uniform sampler2D grain_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_map : filter_linear, repeat_disable;
uniform vec4 glow_rect = vec4(-56.0, -56.0, 112.0, 112.0);

varying vec3 local_position;
varying vec3 world_position;
varying float up;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

// Distance to the nearest edge between two random cells: cracks and broken slabs.
float crack_distance(vec2 point) {
	vec2 cell = floor(point);
	float nearest = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = cell + vec2(float(x), float(y));
			vec2 centre = at + vec2(hash_cell(at), hash_cell(at + 19.7)) * 0.9;
			float d = length(point - centre);
			if (d < nearest) {
				second = nearest;
				nearest = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - nearest;
}

void vertex() {
	local_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y;
}

void fragment() {
	vec2 point = local_position.xz;
	float patches = value_noise(point * 0.23);
	float grit = value_noise(point * 2.3);
	float grain = dot(texture(grain_map, point / 5.0).rgb, vec3(0.299, 0.587, 0.114)) / 0.33;
	vec3 color;
	vec3 shine = vec3(0.0);

	if (up > 0.7) {
		float slab = crack_distance(point * 0.42 + vec2(patches, grit) * 0.3);
		color = mix(rock_dark.rgb, rock_light.rgb, patches * 0.7 + grit * 0.3);
		color *= mix(0.5, 1.0, smoothstep(0.015, 0.09, slab)) * mix(1.0, grain, 0.5);
		float radius = length(point) + (patches - 0.5) * 1.6 + (grit - 0.5) * 0.5;
		float worn = trail_band.y > 0.0
				? smoothstep(trail_band.x - 0.35, trail_band.x + 0.5, radius) * (1.0 - smoothstep(trail_band.y - 0.5, trail_band.y + 0.35, radius))
				: 1.0 - smoothstep(trail_band.x - 1.5, trail_band.x, radius);
		if (trail_road.z > 0.0) {
			float off = abs(point.y + (patches - 0.5) * 2.4) + (grit - 0.5) * 0.8;
			float road = (1.0 - smoothstep(trail_road.z - 1.6, trail_road.z + 0.8, off))
					* smoothstep(trail_road.x - 2.0, trail_road.x + 2.0, point.x) * (1.0 - smoothstep(trail_road.y - 3.0, trail_road.y, point.x));
			worn = max(worn, road * (0.55 + 0.45 * patches));
		}
		vec3 path = trail.rgb * (0.75 + 0.45 * patches) * mix(1.0, grain, 0.55);
		path *= mix(0.82, 1.0, smoothstep(0.01, 0.05, crack_distance(point * 1.1)));
		color = mix(color, path, worn * 0.88);
		float vein_field = smoothstep(0.55, 0.8, value_noise(point * 0.13 + 31.0));
		shine = vein.rgb * (1.0 - smoothstep(0.0, 0.035, slab)) * vein_field * (1.0 - worn) * 0.65;
		if (seal_radius > 0.0) {
			float line = 1.0 - smoothstep(0.04, 0.11, abs(length(point) - seal_radius));
			float angle = atan(point.y, point.x);
			float tick = step(0.6, hash_cell(floor(vec2(angle * seal_radius * 1.4, 0.0))));
			float ticks = tick * (1.0 - smoothstep(0.2, 0.3, abs(length(point) - seal_radius - 0.42)));
			// Broken in places: the seal no longer holds.
			float broken = smoothstep(0.34, 0.46, value_noise(vec2(angle * 6.0, seal_radius)));
			color = mix(color, seal.rgb * 0.45, max(line, ticks) * 0.8);
			shine += seal.rgb * max(line, ticks) * broken * 0.5;
		}
	} else {
		float height = world_position.y;
		float along = atan(local_position.z, local_position.x) * length(point);
		float strata = value_noise(vec2(along * 0.35, height * 2.4)) * 0.6 + value_noise(vec2(along * 1.5, height * 0.7)) * 0.4;
		float slab = crack_distance(vec2(along * 0.55, height * 0.9));
		color = mix(rock_dark.rgb, rock_light.rgb * 1.15, strata);
		color *= mix(0.45, 1.0, smoothstep(0.02, 0.12, slab));
		color *= 1.0 - 0.85 * smoothstep(-1.0, -7.5, height);
		// A pale lip right under the edge, so every ledge reads from above.
		color += rock_light.rgb * 0.7 * smoothstep(-0.4, 0.0, height);
		shine = vein.rgb * smoothstep(-3.5, -8.0, height) * 0.16 + under_light.rgb * smoothstep(-2.0, -9.0, height);
	}

	vec3 glow = texture(glow_map, (world_position.xz - glow_rect.xy) / glow_rect.zw).rgb
			* smoothstep(-3.0, -0.2, world_position.y);
	ALBEDO = color + glow * 0.2;
	ROUGHNESS = 1.0;
	EMISSION = color * glow * 1.4 + glow * 0.04 + shine;
}
