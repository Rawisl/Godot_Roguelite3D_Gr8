shader_type spatial;
// The copy of a sacrificed model (demon_husk.gd): it lights up, breaks into grains and is drawn into the altar.
// Starts in the colours of demon flesh, so the change from the real model does not show.
render_mode cull_back, world_vertex_coords;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.6, 0.1, 0.42, 1.0);
uniform vec4 ink_color : source_color = vec4(0.1, 0.01, 0.1, 1.0);
// Set by the script.
uniform vec3 sink = vec3(0.0);
uniform float share = 0.0;
uniform float calm = 1.0;
// Grains a metre, and the share of its time at which it starts to break up.
uniform float grains = 9.0;
uniform float break_at : hint_range(0.0, 0.9) = 0.25;

varying vec3 rest;
varying vec3 tint;

void vertex() {
	rest = VERTEX;
	tint = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	float gone = smoothstep(break_at, 1.0, share);
	// Drawn together a little while it lights up, then all the way in.
	float pull = 0.06 * smoothstep(0.0, break_at, share) + 0.85 * gone * gone;
	VERTEX = mix(VERTEX, sink, pull);
}

void fragment() {
	vec3 cell = floor(rest * grains);
	float own = fract(sin(dot(cell, vec3(41.3, 289.1, 113.7))) * 43758.5453);
	float gone = smoothstep(break_at, 1.0, share);
	if (own < gone) {
		discard;
	}
	float edge = (1.0 - smoothstep(0.0, 0.18, own - gone)) * step(0.001, gone);
	float heat = smoothstep(0.0, break_at, share) * (1.0 - gone);
	ALBEDO = mix(texture(albedo_texture, UV).rgb * tint, ink_color.rgb, gone);
	EMISSION = glow_color.rgb * heat * 0.9 * calm + mix(glow_color.rgb, core_color.rgb, 0.4) * edge;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
