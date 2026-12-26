shader_type spatial;
// Hide of the Chained Dragon: as demon_flesh, and at its death it burns to coal and crumbles away in plates from the end of
// its tail to its head, the edge of what is left red-hot.
// Skin, bone and gore of the dark point demons: the colours painted on the vertices times one texture, with a thin
// violet light along the edges of the body, so a dark demon stands off ground as dark as itself.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/boss_hide.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
// Tints or darkens the whole race.
uniform vec4 albedo_color : source_color = vec4(1.0);

group_uniforms rim;
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
// 0 for none.
uniform float rim_strength : hint_range(0.0, 4.0) = 2.0;
// How far it reaches in from the edge: 0 hardly at all, 1 over the whole body.
uniform float rim_width : hint_range(0.0, 1.0) = 0.6;
// Share of it that is left on faces turned to the ground.
uniform float rim_below : hint_range(0.0, 1.0) = 0.25;

group_uniforms death;
uniform vec4 coal_color : source_color = vec4(0.07, 0.045, 0.04, 1.0);
uniform vec4 ember_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
// Metres of its own space the crumbling runs over, from and to.
uniform vec2 ends = vec2(-8.0, 6.5);
// Plates to a metre.
uniform float plates = 2.3;
// Set by the script, 0 to 1.
uniform float charred = 0.0;
uniform float gone = 0.0;

varying vec3 own;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// A number of the plate a point is in, and how near its border it is.
vec2 plate_at(vec3 p) {
	vec3 cell = floor(p);
	float first = 9.0;
	float second = 9.0;
	float number = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 at = cell + vec3(float(x), float(y), float(z));
				vec3 h = hash3(at);
				float gap = length(at + h - p);
				if (gap < first) {
					second = first;
					first = gap;
					number = h.x;
				} else if (gap < second) {
					second = gap;
				}
			}
		}
	}
	return vec2(number, second - first);
}

void vertex() {
	own = VERTEX;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	// The light along the edge keeps to the shape of the body: on every crease it would only glitter.
	vec3 smooth_normal = NORMAL;
	HideDetail hide = hide_at(UV, COLOR.rgb);
	NORMAL = hide_normal(NORMAL, dFdx(VERTEX), dFdy(VERTEX), vec2(dFdx(hide.height), dFdy(hide.height)));
	ALBEDO = albedo_color.rgb * hide.paint * texture(albedo_texture, UV).rgb;
	METALLIC = 0.0;
	SPECULAR = hide.shine;
	ROUGHNESS = hide.rough;
	float edge = 1.0 - clamp(dot(smooth_normal, VIEW), 0.0, 1.0);
	float up = (INV_VIEW_MATRIX * vec4(smooth_normal, 0.0)).y;
	float rim = smoothstep(1.0 - rim_width, 1.0, edge) * mix(rim_below, 1.0, smoothstep(-0.4, 0.5, up));
	EMISSION = rim_color.rgb * rim * rim_strength * mix(0.55, 1.15, hide.stain) * (1.0 - charred);
	if (charred > 0.0 || gone > 0.0) {
		vec2 plate = plate_at(own * plates);
		float place = clamp((own.z - ends.x) / (ends.y - ends.x), 0.0, 1.0);
		// How long a plate still holds.
		float left = place * 0.72 + plate.x * 0.28 - gone * 1.02;
		if (left < 0.0) {
			discard;
		}
		ALBEDO = mix(ALBEDO, coal_color.rgb * (0.6 + 0.8 * plate.x), charred);
		float seam = 1.0 - smoothstep(0.0, 0.13, plate.y);
		float near = gone > 0.0 ? 1.0 - smoothstep(0.0, 0.12, left) : 0.0;
		float glow = seam * charred * (0.25 + 0.75 * near) + near * near * 0.7;
		EMISSION += mix(ember_color.rgb, core_color.rgb, near * near * near * 0.6) * glow * 1.15;
	}
}
