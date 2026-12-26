// The bare ground of the dark point: one level surface whose stains, cracks and pebbles are only painted, laid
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

// Drifts of ash and scorched ground, broad patches that break up the even floor.
uniform vec4 ash : source_color = vec4(0.52, 0.51, 0.53, 1.0);
uniform vec4 scorch : source_color = vec4(0.05, 0.045, 0.055, 1.0);
uniform float ash_amount : hint_range(0.0, 1.0) = 0.45;
uniform float scorch_amount : hint_range(0.0, 1.0) = 0.6;
uniform float patch_size = 60.0;
// How far the dark lines of the cracks painted in the textures are lifted to the ground round them: 0 not at all.
uniform float crack_fade : hint_range(0.0, 1.0) = 0.0;
// How the cracks lie, see ground_relief.gdshaderinc.
uniform sampler2D ground_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hub_relief : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D spawn_relief : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;

#include "res://art/shaders/ground_relief.gdshaderinc"

// A place on the ground and what one pixel covers there: the textures are read with it, not with the pixel's
// neighbours, which a look into a crack tears apart.
struct Ground {
	vec2 place;
	vec2 across;
	vec2 down;
};

#define LAID(painting, uv, turn, size, at) textureGrad(painting, uv, (turn) * at.across / (size), (turn) * at.down / (size))

// The spawn zone this place is nearest to: its middle, and each zone turned its own way.
int zone_near(vec2 place) {
	int near = 0;
	float least = 1e9;
	for (int i = 0; i < 4; i++) {
		vec2 gap = place - spawn_zones[i].xy;
		float far = dot(gap, gap);
		if (far < least) {
			near = i;
			least = far;
		}
	}
	return near;
}

mat2 zone_turn(int zone) {
	float turn = float(zone) * 1.9;
	return mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
}

bool on_sheet(vec2 at) {
	return max(abs(at.x), abs(at.y)) < 0.5;
}

vec3 burnt(vec3 around, Ground at) {
	int zone = zone_near(at.place);
	mat2 turn = zone_turn(zone);
	vec2 spot = turn * (at.place - spawn_zones[zone].xy) / spawn_size;
	if (!on_sheet(spot)) {
		return around;
	}
	vec4 cinder = LAID(spawn, spot + 0.5, turn, spawn_size, at);
	return mix(around, mix(mix(spawn_dark.rgb, spawn_light.rgb, cinder.r), spawn_vein.rgb, cinder.g), cinder.a);
}

// shade without its thin dark lines: never much darker than around, the same place read far out of focus.
float without_cracks(float shade, float around) {
	return mix(shade, max(shade, around - 0.04), crack_fade);
}

// Ash and scorch over the bare ground, frayed by its own stains.
vec3 weathered(vec3 bare, vec2 place, float shade) {
	float fray = (shade - 0.5) * 0.34;
	float drift = textureLod(ground, place / patch_size + 0.37, 5.0).r + fray;
	float fire = textureLod(ground, place.yx / (patch_size * 0.8) + 0.71, 5.0).r - fray;
	bare = mix(bare, ash.rgb * (0.55 + 0.6 * shade), smoothstep(0.58, 0.68, drift) * ash_amount);
	return mix(bare, scorch.rgb * (0.6 + 0.8 * shade), smoothstep(0.42, 0.33, fire) * scorch_amount);
}

vec3 ground_color(Ground at) {
	float shade = LAID(ground, at.place / ground_size, mat2(1.0), ground_size, at).r;
	shade = without_cracks(shade, textureLod(ground, at.place / ground_size, 5.0).r);
	// A second, larger and turned copy over it, so the repeat does not show.
	mat2 aside = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float wide = LAID(ground, aside * at.place / (ground_size * 2.7), aside, ground_size * 2.7, at).r;
	wide = without_cracks(wide, textureLod(ground, aside * at.place / (ground_size * 2.7), 5.0).r);
	vec3 bare = mix(ground_dark.rgb, ground_light.rgb, clamp(shade + (wide - 0.5) * 0.7, 0.0, 1.0));
	bare = weathered(bare, at.place, shade);
	vec2 spot = at.place / hub_size;
	if (on_sheet(spot)) {
		vec4 worn = LAID(hub, spot + 0.5, mat2(1.0), hub_size, at);
		worn.r = without_cracks(worn.r, textureLod(hub, spot + 0.5, 5.0).r);
		bare = mix(bare, mix(hub_dark.rgb, hub_light.rgb, worn.r), worn.a);
	}
	return burnt(bare, at);
}

// How the ground falls here, x and z, and how deep it lies (z).
vec3 ground_lie(Ground at) {
	vec4 stored = LAID(ground_relief, at.place / ground_size, mat2(1.0), ground_size, at);
	vec3 lie = vec3(slope_of(stored), depth_of(stored));
	vec2 spot = at.place / hub_size;
	if (on_sheet(spot)) {
		stored = LAID(hub_relief, spot + 0.5, mat2(1.0), hub_size, at);
		lie = mix(lie, vec3(slope_of(stored), depth_of(stored)), stored.a);
	}
	int zone = zone_near(at.place);
	mat2 turn = zone_turn(zone);
	spot = turn * (at.place - spawn_zones[zone].xy) / spawn_size;
	if (on_sheet(spot)) {
		stored = LAID(spawn_relief, spot + 0.5, turn, spawn_size, at);
		lie = mix(lie, vec3(slope_of(stored) * turn, depth_of(stored)), stored.a);
	}
	return lie;
}
