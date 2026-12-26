shader_type spatial;
// The burning strip of ground (fire_ground.gd): earth scorched black, molten cracks in it and a rim of
// embers, so the ground that hurts can be told from the rest. UV is in metres: x across, y along.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/fire_sword.gdshaderinc"
#include "res://art/shaders/fire_sword_ground.gdshaderinc"

uniform float scorch : hint_range(0.0, 1.0) = 0.62;
// Metres the rim wanders in and out.
uniform float ragged = 0.34;
uniform float rim_width = 0.1;
// Metres the corners are rounded by.
uniform float end_round = 0.95;
uniform float strength = 1.0;

// The strips of one blow lie side by side: no two alike.
varying flat float own;

void vertex() {
	own = seed + float(INSTANCE_ID) * 0.37;
}

void fragment() {
	vec2 at = UV + vec2(own * 7.0, own * 3.0);
	float coarse = texture(noise_tex, at * 0.21).r;
	float lumps = texture(noise_tex, at * 0.62).b;
	float veins = texture(noise_tex, at * vec2(0.34, 0.27)).g;
	float small_veins = texture(noise_tex, at.yx * 0.71 + 0.37).g;

	float burnt = burning_for(UV.x + (coarse - 0.5) * 0.5, UV.y);
	float hot = fresh(burnt);
	float out_now = still_burning(coarse);
	// Both ends are rounded off.
	float past_end = max(max(end_round - UV.y, UV.y - (whole - end_round)), 0.0);
	float across = max(abs(UV.x) - (half_width - end_round), 0.0);
	float inside = end_round - length(vec2(across, past_end)) - ragged * (coarse * 0.6 + lumps * 0.4);
	inside = min(inside, half_width - abs(UV.x));
	float cover = smoothstep(0.0, 0.16, inside) * step(0.0, burnt);

	float breath = 0.5 + 0.5 * sin(clock * 2.3 + coarse * 14.0);
	float soot = cover * mix(0.7, 1.0, lumps) * scorch * (1.0 - smoothstep(life, life + fade_time, now));
	vec4 acc = vec4(soot_color.rgb * soot, soot);

	// Ground still glowing right behind the wave, sinking into the cracks as it cools.
	float glow_heat = 0.12 + (lumps - 0.5) * 0.9 + (coarse - 0.5) * 0.6 + hot * 0.75 + breath * 0.05;
	float glow = smoothstep(0.1, 0.45, glow_heat) * cover * out_now;
	acc = vec4(fire_ramp(glow_heat * 0.9) * glow, glow * 0.8) + acc * (1.0 - glow * 0.8);

	float crack = max(smoothstep(0.7, 0.93, veins), smoothstep(0.8, 0.97, small_veins) * 0.7) * cover * out_now;
	float crack_heat = 0.5 + hot * 0.5 + breath * 0.12;
	acc = vec4(fire_ramp(crack_heat) * crack, crack * 0.85) + acc * (1.0 - crack * 0.85);

	float rim = exp(-abs(inside - 0.1) / rim_width) * step(0.0, burnt) * out_now * mix(0.45, 1.0, lumps);
	acc = vec4(fire_ramp(0.45 + hot * 0.4 + breath * 0.08) * rim, rim * 0.7) + acc * (1.0 - rim * 0.7);

	acc *= strength;
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
