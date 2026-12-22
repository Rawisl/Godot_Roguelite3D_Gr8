// The bare ground of the dark point: one level surface whose stains, cracks and pebbles are only colour, laid
// over the map by place, so the floor and the frayed edge of a lane's track meet without a seam.

// How light the ground is. Fits itself on every side.
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_enable;
// Metres one copy of it covers.
uniform float ground_size = 21.0;
uniform vec4 ground_dark : source_color = vec4(0.25, 0.232, 0.275, 1.0);
uniform vec4 ground_light : source_color = vec4(0.39, 0.365, 0.42, 1.0);
// The ground trodden bare round the middle of the map, where the tracks end: R how light it is,
// A how much of it covers the rest. hub_size metres a side.
uniform sampler2D hub : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float hub_size = 40.0;
uniform vec4 hub_dark : source_color = vec4(0.215, 0.198, 0.24, 1.0);
uniform vec4 hub_light : source_color = vec4(0.425, 0.395, 0.455, 1.0);
// The burnt ground of the spawn zones: R how light it is, G its veins, A how much of it covers the rest. spawn_size
// metres a side; spawn_zones holds the middle of each zone, x and z.
uniform sampler2D spawn : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float spawn_size = 20.0;
uniform vec4 spawn_zones[4];
uniform vec4 spawn_dark : source_color = vec4(0.055, 0.035, 0.065, 1.0);
uniform vec4 spawn_light : source_color = vec4(0.3, 0.2, 0.32, 1.0);
uniform vec4 spawn_vein : source_color = vec4(0.42, 0.08, 0.46, 1.0);

vec3 burnt(vec3 around, vec2 place) {
	int near = 0;
	for (int i = 1; i < 4; i++) {
		if (distance(place, spawn_zones[i].xy) < distance(place, spawn_zones[near].xy)) {
			near = i;
		}
	}
	// Each zone turned its own way.
	float turn = float(near) * 1.9;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (place - spawn_zones[near].xy) / spawn_size;
	vec4 ash = texture(spawn, at + 0.5) * step(max(abs(at.x), abs(at.y)), 0.5);
	return mix(around, mix(mix(spawn_dark.rgb, spawn_light.rgb, ash.r), spawn_vein.rgb, ash.g), ash.a);
}

vec3 ground_color(vec2 place) {
	float shade = texture(ground, place / ground_size).r;
	// A second, larger and turned copy over it, so the repeat does not show.
	float wide = texture(ground, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * place / (ground_size * 2.7)).r;
	vec3 bare = mix(ground_dark.rgb, ground_light.rgb, clamp(shade + (wide - 0.5) * 0.7, 0.0, 1.0));
	vec2 at = place / hub_size + 0.5;
	vec4 worn = texture(hub, at) * step(max(abs(at.x - 0.5), abs(at.y - 0.5)), 0.5);
	return burnt(mix(bare, mix(hub_dark.rgb, hub_light.rgb, worn.r), worn.a), place);
}
