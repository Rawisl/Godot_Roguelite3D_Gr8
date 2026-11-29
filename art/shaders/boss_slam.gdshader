shader_type spatial;
// Bulwark ground slam VFX: brief centre contact glow, fixed branching dark cracks fading out,
// a broad pressure band with wind streaks that ends exactly at the slam radius, soft ash-grey dust puffs,
// and material-selected unshaded rock chips. Nothing is drawn on the floor at or beyond the slam radius.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform float rock_mode = 0.0;
uniform vec4 rock_color : source_color = vec4(1.0);

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 crack_rim_color : source_color = vec4(1.0);
uniform vec4 crack_halo_color : source_color = vec4(1.0);
uniform vec4 shockwave_color : source_color = vec4(1.0);
uniform vec4 dust_color : source_color = vec4(1.0);
uniform vec4 dust_cool_color : source_color = vec4(1.0);
uniform vec4 crack_stone_color : source_color = vec4(1.0);

uniform float base_radius = 3.0;
uniform float ground_padding_ratio = 1.15;

uniform float flash_peak_time = 0.04;
uniform float flash_end_time = 0.22;
uniform float flash_diameter = 0.36;
uniform float flash_alpha = 0.6;

uniform float crack_reveal_start = 0.02;
uniform float crack_reveal_end = 0.18;
uniform float crack_cool_start = 0.25;
uniform float crack_cool_end = 0.70;
uniform float crack_stone_time = 1.00;
uniform float crack_faint_time = 1.80;
uniform float crack_end_time = 2.50;
uniform float crack_main_width = 0.042;
uniform float crack_fork_width = 0.018;
uniform float crack_halo_width = 0.036;
uniform float crack_min_reach_ratio = 0.55;
uniform float crack_max_reach_ratio = 0.85;
uniform float crack_alpha = 0.95;
uniform float crack_halo_alpha = 0.45;

// air_trail_width is the band thickness as a ratio of the slam radius; air_leading_width is unused.
uniform float air_start_time = 0.08;
uniform float air_peak_time = 0.18;
uniform float air_fade_time = 0.45;
uniform float air_end_time = 0.47;
uniform float air_leading_width = 0.06;
uniform float air_trail_width = 0.34;
uniform float air_wobble_amp = 0.025;
uniform float air_streak_height = 0.16;
uniform float air_leading_alpha = 0.62;
uniform float air_trail_alpha = 0.18;
uniform float air_streak_count = 44.0;

uniform float dust_start_time = 0.10;
uniform float dust_rise_time = 0.24;
uniform float dust_broad_time = 0.55;
uniform float dust_settle_time = 1.00;
uniform float dust_end_time = 2.50;
uniform float dust_lobe_width = 1.55;
// Puffs per dust quad (the second quad uses one fewer) and their size range in metres at R = 3.
uniform int dust_lobe_count = 8;
uniform float dust_lobe_min_radius = 0.30;
uniform float dust_lobe_max_radius = 0.55;
uniform float dust_peak_height = 0.92;
uniform float dust_settled_height = 0.28;
uniform float dust_drift_start_ratio = 0.35;
uniform float dust_drift_end_ratio = 0.75;
uniform float dust_max_spread_ratio = 1.80;
uniform float dust_peak_alpha = 0.6;

// Packed two-vector quad payload:
// fx_state: (reference_age_seconds, opacity, flash_strength, layer_id [0 floor, 1 DustA, 2 DustB])
// fx_shape: (stable_seed, radius_scale, intensity, reserved)
instance uniform vec4 fx_state = vec4(0.0, 1.0, 1.0, 0.0);
instance uniform vec4 fx_shape = vec4(0.0, 1.0, 1.0, 0.0);

float hash11(float p) {
	return fract(sin(p * 127.1 + 311.7) * 43758.5453123);
}

float ang_diff(float a, float b) {
	return abs(atan(sin(a - b), cos(a - b)));
}

// Front of the pressure band: fast ease-out from near the centre, reaching exactly the slam radius at air_end_time.
float pressure_front_radius(float age_s) {
	float u = clamp((age_s - air_start_time) / max(air_end_time - air_start_time, 0.001), 0.0, 1.0);
	return base_radius * (0.12 + 0.88 * (1.0 - pow(1.0 - u, 1.8)));
}

// Shared fade of the pressure band: ramps in after air_start_time, fades out between air_peak_time and air_end_time.
float pressure_envelope(float age_s) {
	float ramp_in = smoothstep(air_start_time, air_start_time + 0.04, age_s);
	float fade = 1.0 - smoothstep(air_peak_time, air_end_time, age_s);
	return ramp_in * fade;
}

vec4 premul_over(vec4 top, vec4 bottom) {
	return top + bottom * (1.0 - clamp(top.a, 0.0, 1.0));
}

void crack_knot_eval(float r_norm, float k1, float k2, float k3, float k4, out float ang_off, out float d_off_du) {
	float u = clamp(r_norm, 0.0, 1.0) * 4.0;
	if (u < 1.0) {
		ang_off = mix(0.0, k1, u);
		d_off_du = k1 * 4.0;
	} else if (u < 2.0) {
		ang_off = mix(k1, k2, u - 1.0);
		d_off_du = (k2 - k1) * 4.0;
	} else if (u < 3.0) {
		ang_off = mix(k2, k3, u - 2.0);
		d_off_du = (k3 - k2) * 4.0;
	} else {
		ang_off = mix(k3, k4, u - 3.0);
		d_off_du = (k4 - k3) * 4.0;
	}
}

vec4 eval_cracks(vec2 ref_m, float r_m, float theta, float age_s, float seed, float flash_strength) {
	if (age_s < crack_reveal_start || age_s >= crack_end_time) {
		return vec4(0.0);
	}
	float rev_u = clamp((age_s - crack_reveal_start) / max(crack_reveal_end - crack_reveal_start, 0.001), 0.0, 1.0);
	float reveal_frac = 1.0 - pow(1.0 - rev_u, 1.65);

	float min_edge = 10.0;

	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float ang0 = (fi + 0.5) * (TAU / 6.0) + (hash11(seed * 13.7 + fi * 5.3) - 0.5) * 0.42;
		float tip_r = mix(crack_min_reach_ratio, crack_max_reach_ratio, hash11(seed * 19.1 + fi * 7.1)) * base_radius;
		float reveal_r = tip_r * reveal_frac;

		float k1 = (hash11(seed * 23.1 + fi * 3.7 + 1.0) - 0.5) * 0.24;
		float s1 = (k1 >= 0.0) ? -1.0 : 1.0;
		float k2 = s1 * (0.07 + 0.13 * hash11(seed * 29.3 + fi * 4.1 + 2.0));
		float s2 = (k2 >= 0.0) ? -1.0 : 1.0;
		float k3 = s2 * (0.07 + 0.13 * hash11(seed * 31.7 + fi * 6.1 + 3.0));
		float k4 = k3 + (hash11(seed * 37.9 + fi * 8.3 + 4.0) - 0.5) * 0.18;

		float r_norm = clamp(r_m / max(tip_r, 0.01), 0.0, 1.0);
		float off_main = 0.0;
		float d_off_du = 0.0;
		crack_knot_eval(r_norm, k1, k2, k3, k4, off_main, d_off_du);

		float slope = (d_off_du / max(tip_r, 0.01)) * r_m;
		float d_ang = ang_diff(theta, ang0 + off_main);
		float perp = (d_ang * r_m) / sqrt(1.0 + slope * slope);
		float end_clamp = max(r_m - reveal_r, 0.0);
		float dist_main = length(vec2(perp, end_clamp));
		float hw_main = mix(crack_main_width * 0.5, 0.004, r_norm);
		min_edge = min(min_edge, dist_main - hw_main);

		// Divergent child fork 0 and fork 1
		for (int c = 0; c < 2; c++) {
			float fc = float(c);
			float tb = (c == 0)
				? mix(0.28, 0.42, hash11(seed * 41.3 + fi * 9.7))
				: mix(0.52, 0.68, hash11(seed * 43.9 + fi * 11.3));
			float r_b = tip_r * tb;
			float child_len = mix(0.22, 0.36, hash11(seed * 47.1 + fi * 13.1 + fc * 3.0)) * tip_r;
			float r_b_end = min(r_b + child_len, reveal_r);
			if (r_b_end > r_b + 0.01) {
				float parent_off = 0.0;
				float dummy_d = 0.0;
				crack_knot_eval(tb, k1, k2, k3, k4, parent_off, dummy_d);
				float dir_sign = ((mod(fi + fc, 2.0)) < 0.5) ? 1.0 : -1.0;
				float diverge = dir_sign * mix(0.26, 0.44, hash11(seed * 53.3 + fi * 7.9 + fc * 5.0));
				float u_c = clamp((r_m - r_b) / max(child_len, 0.01), 0.0, 1.0);
				float jag_c = sin(u_c * PI) * dir_sign * 0.05;
				float child_ang = ang0 + parent_off + diverge * u_c + jag_c;
				float c_slope = (diverge / max(child_len, 0.01)) * r_m;
				float c_perp = (ang_diff(theta, child_ang) * r_m) / sqrt(1.0 + c_slope * c_slope);
				float c_clamp = max(r_b - r_m, 0.0) + max(r_m - r_b_end, 0.0);
				float dist_child = length(vec2(c_perp, c_clamp));
				float hw_child = mix(crack_fork_width * 0.5, 0.0025, u_c);
				min_edge = min(min_edge, dist_child - hw_child);
			}
		}
	}

	// Small central fracture hub joining the primary branches
	float hub_edge = r_m - crack_main_width * 0.55 * reveal_frac;
	min_edge = min(min_edge, hub_edge);

	float aa = max(fwidth(min_edge), 0.002) + 0.003;
	float core_mask = 1.0 - smoothstep(-aa, aa, min_edge);

	// Cracks never reach the slam radius: soft fade over the last stretch, zero past 0.95R.
	float reach_fade = 1.0 - smoothstep(0.85 * base_radius, 0.95 * base_radius, r_m);

	float outside = max(min_edge, 0.0);
	float halo_limit = min(crack_halo_width, 0.04);
	float cool_u = smoothstep(crack_cool_start, crack_cool_end, age_s);
	float halo_mask = exp(-outside / max(halo_limit * 0.35, 0.004))
		* (1.0 - smoothstep(halo_limit * 0.55, halo_limit, outside))
		* mix(1.0, 0.5, cool_u) * crack_halo_alpha * mix(0.6, 1.0, flash_strength);

	// Lifetime alpha envelope: dark from the first frame, fading out until crack_end_time
	float alpha_env = smoothstep(crack_reveal_start, crack_reveal_start + 0.06, age_s);
	if (age_s > crack_reveal_end) {
		float u_stone = smoothstep(crack_reveal_end, crack_stone_time, age_s);
		float u_faint = smoothstep(crack_stone_time, crack_faint_time, age_s);
		float u_end = smoothstep(crack_faint_time, crack_end_time, age_s);
		float tail_a = mix(1.0, 0.72, u_stone);
		tail_a = mix(tail_a, 0.22, u_faint);
		tail_a *= (1.0 - u_end);
		alpha_env *= tail_a;
	}

	// Charcoal core with a slightly lighter dark-grey edge
	float edge_t = smoothstep(-0.012, 0.0, min_edge);
	vec3 core_col = mix(crack_stone_color.rgb, crack_rim_color.rgb, edge_t * 0.9);

	float c_a = clamp(core_mask * crack_alpha * alpha_env * reach_fade, 0.0, 1.0);
	float h_a = clamp(halo_mask * alpha_env * reach_fade, 0.0, 1.0);
	vec4 halo_prem = vec4(crack_halo_color.rgb * h_a, h_a);
	vec4 core_prem = vec4(core_col * c_a, c_a);
	return premul_over(core_prem, halo_prem);
}

vec4 eval_contact_flash(float r_m, float theta, float age_s, float seed, float flash_strength) {
	if (age_s >= flash_end_time) {
		return vec4(0.0);
	}
	float env = 0.0;
	if (age_s <= flash_peak_time) {
		float u = clamp(age_s / max(flash_peak_time, 0.001), 0.0, 1.0);
		env = mix(0.65, 1.0, 1.0 - pow(1.0 - u, 2.0));
	} else {
		float u = clamp((age_s - flash_peak_time) / max(flash_end_time - flash_peak_time, 0.001), 0.0, 1.0);
		env = pow(1.0 - u, 2.2);
	}
	float r_half = flash_diameter * 0.5 * mix(0.72, 1.0, clamp(age_s / max(flash_peak_time, 0.001), 0.0, 1.0));
	float spikes = pow(max(cos(theta * 6.0 + seed * 17.3), 0.0), 3.0) * 0.55
		+ pow(max(sin(theta * 4.0 - seed * 9.1), 0.0), 4.0) * 0.45;
	float r_eff = r_half * (1.0 + spikes * 0.55);
	float aa = max(fwidth(r_m), 0.003) + 0.015;
	float mask = 1.0 - smoothstep(r_eff * 0.35, r_eff + aa, r_m);
	float core_w = 1.0 - smoothstep(0.0, r_half * 0.65, r_m);

	vec3 col = mix(crack_rim_color.rgb, core_color.rgb, clamp(flash_strength, 0.0, 1.0) * (0.65 + 0.35 * core_w));
	float a = clamp(mask * env * flash_alpha * mix(0.45, 1.0, flash_strength), 0.0, 1.0);
	return vec4(col * a, a);
}

// Broad translucent pressure band rushing outward: bright leading half, soft trailing blur and curved
// radial wind streaks breaking it up. Fully faded by the time its front reaches the slam radius.
vec4 eval_air_floor(float r_m, float theta, float age_s, float seed, float flash_strength) {
	if (age_s < air_start_time || age_s >= air_end_time) {
		return vec4(0.0);
	}
	float r_front = pressure_front_radius(age_s);
	float band_w = max(air_trail_width, 0.05) * base_radius;

	float wobble = (sin(theta * 5.0 + seed * 11.3) * 0.55 + cos(theta * 9.0 - seed * 7.1) * 0.45) * air_wobble_amp;
	float sd = r_m - (r_front + wobble);
	float t = clamp(-sd / band_w, 0.0, 1.0);

	float front_soft = 1.0 - smoothstep(0.0, 0.14, sd);
	float trail_soft = 1.0 - smoothstep(0.35, 0.95, -sd / band_w);
	float lead = 0.50 + 0.50 * (1.0 - smoothstep(0.0, 0.5, t));
	float band = front_soft * trail_soft * lead;

	// Curved radial streaks: angular cells sheared by depth into the band
	float sc = (theta + (1.0 - t) * 0.35) * (air_streak_count / TAU);
	float cell = floor(sc);
	float f = fract(sc);
	float on = step(0.40, hash11(cell * 1.37 + seed * 31.0));
	float lat = 1.0 - smoothstep(0.05, 0.22, abs(f - 0.5));
	float s0 = hash11(cell * 2.11 + seed * 17.0 + 5.0) * 0.45;
	float s_len = 0.30 + 0.45 * hash11(cell * 3.3 + seed * 3.0);
	float rad = smoothstep(s0, s0 + 0.08, t) * (1.0 - smoothstep(s0 + s_len - 0.14, s0 + s_len, t));
	float streak = on * lat * rad * front_soft * trail_soft;

	float coarse = 0.5 + 0.5 * sin(theta * 3.0 + seed * 6.1) * cos(theta * 5.0 - seed * 2.3);
	float env = pressure_envelope(age_s) * mix(0.9, 1.0, clamp(flash_strength, 0.0, 1.0));
	float a = (band * (0.50 + 0.30 * coarse) * 0.85 + streak * 0.55) * air_leading_alpha * env * 1.35;
	a *= 1.0 - smoothstep(0.90 * base_radius, base_radius, r_m);
	a = clamp(a, 0.0, 0.85);
	return vec4(shockwave_color.rgb * a, a);
}

// One soft rounded dust lobe with a slightly lumpy outline; alpha falls smoothly to zero at its rim.
float puff_mask(vec2 p, vec2 c, float r, float ph) {
	vec2 d = (p - c) / max(r, 0.02);
	float ang = atan(d.y, d.x);
	float lump = 1.0 + 0.14 * sin(ang * 4.0 + ph) + 0.09 * sin(ang * 7.0 - ph * 1.7);
	return 1.0 - smoothstep(0.55, 1.0, length(d) / lump);
}

vec4 eval_dust_and_streaks(float x_m, float y_m, float age_s, float seed, int layer, float flash_strength) {
	vec4 acc = vec4(0.0);

	// 1. Billowing ash-grey puffs: soft lobes that fade to zero toward the floor line
	if (age_s >= dust_start_time && age_s < dust_end_time) {
		float settle_u = smoothstep(dust_broad_time, dust_settle_time, age_s);
		float drift_u = smoothstep(dust_start_time, dust_settle_time, age_s);
		float drift_r = mix(dust_drift_start_ratio, dust_drift_end_ratio, drift_u) * base_radius;
		float height_k = dust_peak_height / 0.92;
		float layer_k = (layer == 1) ? 1.0 : 0.82;
		// Each quad owns a different lobe count so the two layers never repeat the same pattern.
		int lobe_n = (layer == 1) ? dust_lobe_count : max(dust_lobe_count - 1, 1);

		float a_in = smoothstep(dust_start_time, dust_start_time + 0.08, age_s);
		float a_decay = 1.0 - smoothstep(dust_broad_time, 1.40, age_s) * 0.70;
		a_decay *= 1.0 - smoothstep(1.30, 1.80, age_s) * 0.72;
		a_decay *= 1.0 - smoothstep(1.75, dust_end_time, age_s);
		float env = a_in * a_decay;

		float m = 0.0;
		for (int i = 0; i < 12; i++) {
			if (i >= lobe_n) {
				break;
			}
			float fi = float(i);
			float hk = seed * 7.3 + fi * 3.1 + float(layer) * 5.7;
			// Per-lobe randomised start delay, rise speed, drift, size and centre height
			float delay = hash11(hk + 4.1) * 0.14;
			float rise_len = (dust_rise_time - dust_start_time) * mix(0.7, 1.5, hash11(hk + 5.3));
			float rise_u = smoothstep(dust_start_time + delay, dust_start_time + delay + rise_len, age_s);
			float size_g = mix(0.35, 1.0, rise_u) * mix(1.0, 0.70, settle_u) * height_k;
			float r_i = mix(dust_lobe_min_radius, dust_lobe_max_radius, hash11(hk + 1.7)) * size_g * layer_k;
			float x_i = (hash11(hk) * 2.0 - 1.0) * drift_r * mix(0.6, 1.0, hash11(hk + 2.9));
			float lift = hash11(hk + 3.3) * 0.5 * max(dust_peak_height * 0.9 - 2.0 * r_i, 0.0);
			// Centre keeps the lobe bottom at or above the floor line
			float c_i = r_i * mix(0.80, 1.0, rise_u) + lift * rise_u;
			m = max(m, puff_mask(vec2(x_m, y_m), vec2(x_i, c_i), r_i, hk * 2.3));
		}
		float floor_fade = smoothstep(0.0, 0.30 * (dust_peak_height / 0.92), y_m);
		float half_spread = dust_max_spread_ratio * 0.5 * base_radius;
		float spread_mask = 1.0 - smoothstep(half_spread - 0.28, half_spread, abs(x_m));
		// dust_peak_alpha caps each dust quad so the boss and units stay readable through it.
		float d_a = clamp(m * floor_fade * spread_mask * dust_peak_alpha * env, 0.0, dust_peak_alpha);

		float cool_u = smoothstep(0.42, 1.25, age_s);
		vec3 d_col = mix(dust_color.rgb, dust_cool_color.rgb, cool_u);
		d_col = mix(d_col, dust_cool_color.rgb, 0.25 * (1.0 - smoothstep(0.0, 0.8, y_m)));
		acc = vec4(d_col * d_a, d_a);
	}

	// 2. Air rush seen edge-on at the two flanks of the band, hugging the floor; never past the slam radius
	if (layer == 1 && age_s >= air_start_time && age_s < air_end_time) {
		float r_front = pressure_front_radius(age_s);
		float band_w = max(air_trail_width, 0.05) * base_radius * 0.8;
		float sd = abs(x_m) - r_front;
		float t = clamp(-sd / band_w, 0.0, 1.0);
		float band = (1.0 - smoothstep(0.0, 0.14, sd)) * (1.0 - smoothstep(0.45, 1.0, -sd / band_w))
			* (0.55 + 0.45 * (1.0 - smoothstep(0.0, 0.5, t)));
		float h_fade = exp(-y_m / 0.16) * smoothstep(0.0, 0.03, y_m);
		float line = smoothstep(0.35, 0.85, 0.5 + 0.5 * sin(y_m * 75.0 + abs(x_m) * 6.0 + seed * 9.0));
		float edge = 1.0 - smoothstep(0.90 * base_radius, base_radius, abs(x_m));
		float st_a = clamp(band * h_fade * (0.35 + 0.65 * line) * edge * pressure_envelope(age_s)
			* air_leading_alpha * 0.9, 0.0, 0.7);
		vec4 st_prem = vec4(shockwave_color.rgb * st_a, st_a);
		acc = premul_over(st_prem, acc);
	}

	return acc;
}

void fragment() {
	if (rock_mode > 0.5) {
		float a = clamp(COLOR.a, 0.0, 1.0);
		ALBEDO = rock_color.rgb * a;
		ALPHA = a;
	} else {
		float age_s = fx_state.x;
		float opacity = clamp(fx_state.y, 0.0, 1.0);
		float flash_strength = clamp(fx_state.z, 0.0, 1.0);
		int layer = int(fx_state.w + 0.5);
		float seed = fx_shape.x;
		float intensity = clamp(fx_shape.z, 0.0, 2.0);

		vec2 q = 2.0 * UV - 1.0;
		vec4 acc = vec4(0.0);

		if (layer == 0) {
			vec2 p_norm = q * ground_padding_ratio;
			vec2 ref_m = p_norm * base_radius;
			float r_m = length(ref_m);
			float theta = (r_m > 0.0001) ? atan(ref_m.y, ref_m.x) : 0.0;

			// Compositing order: cracks -> contact glow -> pressure band above cracks
			vec4 cracks = eval_cracks(ref_m, r_m, theta, age_s, seed, flash_strength);
			vec4 flash = eval_contact_flash(r_m, theta, age_s, seed, flash_strength);
			vec4 air = eval_air_floor(r_m, theta, age_s, seed, flash_strength);

			acc = premul_over(flash, cracks);
			acc = premul_over(air, acc);

			// The game's telegraph circle has radius R: nothing on the floor is drawn at or beyond it
			acc *= 1.0 - step(base_radius, r_m);
		} else {
			float x_m = q.x * ground_padding_ratio * base_radius;
			float y_m = (1.0 - UV.y) * dust_peak_height;
			acc = eval_dust_and_streaks(x_m, y_m, age_s, seed, layer, flash_strength);
			float side_fade = 1.0 - smoothstep(0.92, 1.0, abs(q.x));
			float top_keep = smoothstep(0.0, 0.05, UV.y);
			acc *= side_fade * top_keep;
		}

		acc *= opacity * intensity;
		ALBEDO = acc.rgb;
		ALPHA = clamp(acc.a, 0.0, 1.0);
	}
}
