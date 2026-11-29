shader_type spatial;
// Enemy explosion: round flash, three-lobe bloom, peripheral puffs and cooling ash puffs.
// Driven by EnemyExplosion via the packed instance uniforms fx_state and fx_bounds
// so it follows pause and time_scale without reading an independent clock.
// Premultiplied alpha blends solid ivory/gold puffs cleanly with a soft amber halo.
// Depth test remains enabled so walls and structures occlude the blast.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 core_color : source_color = vec4(1.0, 0.984314, 0.901961, 1.0);
uniform vec4 body_color : source_color = vec4(1.0, 0.909804, 0.603922, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.827451, 0.301961, 1.0);
uniform vec4 halo_color : source_color = vec4(1.0, 0.690196, 0.180392, 1.0);
uniform vec4 ash_color : source_color = vec4(0.717647, 0.666667, 0.541176, 1.0);

uniform float body_edge = 0.68;
uniform float flash_edge = 0.52;
uniform float core_fraction = 0.46;
uniform float core_softness = 0.14;
uniform float rim_width = 0.075;
uniform float rim_strength = 0.95;
uniform float edge_softness = 0.025;
uniform float halo_width = 0.11;
uniform float halo_reach = 0.96;
uniform float halo_alpha = 0.55;
uniform float notch_depth = 0.048;
uniform float notch_count = 5.0;
uniform float puff_dim = 0.85;
uniform float brightness = 1.25;
// Brightness of the cooling ash puffs; above 1 keeps them lighter than the dark corridor floor.
uniform float ash_brightness = 1.6;
uniform float floor_softness = 0.25;
uniform float bounds_softness = 0.28;

// Packed into two slots per quad: every pooled quad reserves its slots in the shared
// global shader variable buffer, so fewer instance uniforms keeps other effects working.
// fx_state: x fade, y cooling, z flicker, w layer (0 flash, 1 lobe, 2 small or cooling puff).
instance uniform vec4 fx_state = vec4(0.0, 0.0, 1.0, 1.0);
// fx_bounds: xy damage centre on XZ, z blast radius, w floor height.
instance uniform vec4 fx_bounds = vec4(0.0, 0.0, 3.0, 0.0);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fade = fx_state.x;
	float cooling = fx_state.y;
	float flicker = fx_state.z;
	int layer = int(fx_state.w + 0.5);
	vec2 damage_center_xz = fx_bounds.xy;
	float blast_radius = fx_bounds.z;
	float floor_y = fx_bounds.w;
	vec2 q = 2.0 * UV - 1.0;
	float r = length(q);
	float aa = max(fwidth(r), 0.001) + edge_softness;

	float is_puff = step(0.5, float(layer));
	float local_edge = mix(flash_edge, body_edge, is_puff);
	float theta = atan(q.y, q.x);
	float scallop = 0.65 * sin(theta * notch_count + float(layer) * 1.1)
		+ 0.35 * cos(theta * max(notch_count - 2.0, 1.0) - 0.7);
	float r_shape = r - is_puff * notch_depth * scallop;

	float cool = clamp(cooling, 0.0, 1.0) * is_puff;
	float body_k = 1.0 - smoothstep(local_edge - aa, local_edge + aa, r_shape);
	float core_r = mix(flash_edge * 0.82, core_fraction, is_puff);
	float core_k = (1.0 - smoothstep(core_r - aa, core_r + core_softness, r_shape)) * body_k;
	core_k *= 1.0 - smoothstep(0.0, 0.45, cool);

	float rim_fade = 1.0 - smoothstep(max(halo_reach - 0.08, local_edge), halo_reach, r);
	float rim_k = exp(-abs(r_shape - local_edge) / max(rim_width, 0.001))
		* rim_strength * rim_fade * (1.0 - cool * 0.65);

	float halo_fade = 1.0 - smoothstep(max(halo_reach - 0.14, local_edge), halo_reach, r);
	float halo_k = exp(-max(r_shape - local_edge, 0.0) / max(halo_width, 0.001))
		* step(local_edge, r_shape) * halo_alpha * halo_fade * (1.0 - cool * 0.85);

	vec3 hot_core = mix(body_color.rgb, core_color.rgb, clamp(flicker, 0.0, 1.0));
	vec3 warm_body = mix(body_color.rgb, ash_color.rgb, cool);
	vec3 warm_rim = mix(rim_color.rgb, ash_color.rgb, cool * 0.85);

	float h_a = clamp(halo_k, 0.0, 1.0);
	vec4 acc = vec4(halo_color.rgb * h_a, h_a);

	float b_a = clamp(body_k, 0.0, 1.0);
	acc = vec4(warm_body * b_a, b_a) + acc * (1.0 - b_a);

	float r_a = clamp(rim_k, 0.0, 1.0);
	acc = vec4(warm_rim * r_a, r_a) + acc * (1.0 - r_a);

	float c_a = clamp(core_k, 0.0, 1.0);
	acc = vec4(hot_core * c_a, c_a) + acc * (1.0 - c_a);

	float dist_xz = length(world_position.xz - damage_center_xz);
	float rad_mask = 1.0 - smoothstep(max(blast_radius - bounds_softness, 0.0), max(blast_radius, 0.001), dist_xz);
	float floor_mask = smoothstep(floor_y, floor_y + max(floor_softness, 0.001), world_position.y);
	float world_mask = rad_mask * floor_mask;

	float layer_dim = (layer == 2) ? puff_dim : 1.0;
	float flash_dim = (layer == 0) ? mix(0.7, 1.0, clamp(flicker, 0.0, 1.0)) : 1.0;
	acc *= clamp(fade, 0.0, 1.0) * layer_dim * flash_dim * world_mask;

	float bright = mix(1.0, brightness, clamp(flicker, 0.0, 1.0)) * mix(1.0, ash_brightness, cool);
	ALBEDO = acc.rgb * bright;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
