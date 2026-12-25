shader_type spatial;
// Skin of the Shadow Dragon: that of the demons (demon_flesh.gdshader), which also comes apart into splinters with a
// violet edge, and turns to plain shadow where the body goes through the ground.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
group_uniforms rim;
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 2.0;
uniform float rim_width : hint_range(0.0, 1.0) = 0.6;
uniform float rim_below : hint_range(0.0, 1.0) = 0.25;

group_uniforms shadow;
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
uniform float edge_strength : hint_range(0.0, 8.0) = 3.0;
// Splinters across a metre of skin.
uniform float splinters = 24.0;
// Metres over the ground the skin has gone dark by, and the bright line where the two meet.
uniform float dark_height = 1.5;
uniform float line_height = 0.14;
// Set by the script: how much of it is gone, 1 for all; whether it goes from the feet up (1) or everywhere at once (0),
// metres it is tall; and how much of it is shadow near the ground.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float climbs : hint_range(0.0, 1.0) = 0.0;
uniform float tall = 5.0;
uniform float sinking : hint_range(0.0, 1.0) = 0.0;
// Set as it dies: how far light has broken through the skin, and the two ends of the body it goes from and to, in the world.
uniform float cracked : hint_range(0.0, 1.0) = 0.0;
uniform float along_body : hint_range(0.0, 1.0) = 0.0;
uniform vec3 first_end = vec3(0.0);
uniform vec3 last_end = vec3(0.0, 0.0, 1.0);

varying vec3 at_world;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// A number for the splinter a point belongs to.
float splinter(vec2 p) {
	vec2 cell = floor(p);
	float best = 9.0;
	float own = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = vec2(float(x), float(y));
			vec2 spot = hash2(cell + to);
			float gap = length(to + spot - fract(p));
			if (gap < best) {
				best = gap;
				own = spot.x;
			}
		}
	}
	return own;
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	at_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 0.0;
	if (gone > 0.0) {
		float own = splinter(UV * splinters);
		float order = mix(own, clamp(at_world.y / tall, 0.0, 1.0) * 0.7 + own * 0.3, climbs);
		if (along_body > 0.5) {
			vec3 way = last_end - first_end;
			float share = clamp(dot(at_world - first_end, way) / max(dot(way, way), 0.01), 0.0, 1.0);
			float torn = texture(smoke_tex, at_world.xz * 0.31 + at_world.y * 0.23).r;
			order = share * 0.72 + torn * 0.2 + own * 0.08;
		}
		float left = order - gone * 1.02;
		if (left < 0.0) {
			discard;
		}
		edge = 1.0 - smoothstep(0.0, 0.12, left);
	}
	ALBEDO = albedo_color.rgb * COLOR.rgb * texture(albedo_texture, UV).rgb;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	float turned = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float rim = smoothstep(1.0 - rim_width, 1.0, turned) * mix(rim_below, 1.0, smoothstep(-0.4, 0.5, up));
	vec3 light = rim_color.rgb * rim * rim_strength;
	// As it breaks up it is less of a body and more of a shadow.
	float dark = max((1.0 - smoothstep(0.0, dark_height, at_world.y)) * sinking, gone * 0.8);
	ALBEDO = mix(ALBEDO, ink_color.rgb, dark);
	light *= 1.0 - dark * 0.6;
	float line = (1.0 - smoothstep(line_height * 0.4, line_height, at_world.y)) * sinking;
	float web = 0.0;
	if (cracked > 0.0) {
		float reach = texture(smoke_tex, UV * 1.7).r;
		// Thin, crooked, wide in one place and lost in the next.
		vec2 bent = UV * 4.0 + (texture(smoke_tex, UV * 6.0).rg - 0.5) * 0.09;
		float thread = texture(smoke_tex, UV * 3.1 + 0.4).g;
		web = smoothstep(0.7 - thread * 0.6, 0.95, texture(smoke_tex, bent).b) * smoothstep(0.1, 0.45, thread) * smoothstep(1.0 - cracked * 1.1, 1.3 - cracked * 1.1, reach);
	}
	EMISSION = light + edge_color.rgb * max(max(edge, line), web * 1.3) * edge_strength;
}
