shader_type spatial;
// Ground the Brood Queen leaves burning (DemonPool): a scorched crust with fire breathing in its cracks, its light lying
// on the ground beside them, and an edge that smoulders inward. Same shapes and values as demon_ring.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

// Metres the noise is laid over once, how wide the cracks are, how fast the fire wanders under them.
uniform float spread = 7.0;
uniform float crack : hint_range(0.0, 0.5) = 0.1;
uniform float speed = 0.5;
uniform float scorch : hint_range(0.0, 1.0) = 0.82;
// Set per mesh (DemonPool): half the angle of a cone in radians; length over width of a band, 0 for none.
uniform float half_arc : hint_range(0.0, 3.1416) = 3.1416;
uniform float strip = 0.0;
// Set per mesh (BroodFlames): 1 burning to 0 gone out, and metres from its middle that have caught fire yet.
uniform float left = 1.0;
uniform float caught = 100.0;

// Inside the outline by how many metres, less than 0 outside.
float depth_at(vec2 m, vec2 size) {
	if (strip > 0.0) {
		return min(size.x - abs(m.x), size.y - abs(m.y));
	}
	float r = length(m);
	float depth = size.x - r;
	if (half_arc < 3.14) {
		depth = min(depth, r * sin(clamp(half_arc - abs(atan(m.x, m.y)), -1.5708, 1.5708)));
	}
	return depth;
}

void fragment() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz)) * 0.5;
	vec2 m = (UV * 2.0 - 1.0) * size;
	// The world decides the cracks, so that no two pools are alike.
	vec2 p = (m + MODEL_MATRIX[3].xz) / spread;
	float clouds = texture(noise_texture, p * 0.9).r;
	float drift = texture(noise_texture, p * 0.55 + vec2(TIME * 0.021, -TIME * 0.016) * speed * 2.0).r;
	float gap = texture(noise_texture, p + (clouds - 0.5) * 0.05).g;
	float fine = texture(noise_texture, p * 2.7 + 0.31).g;
	float under = smoothstep(0.3, 0.75, drift) * (0.8 + 0.2 * sin(TIME * 3.0 + clouds * 12.0));
	float depth = depth_at(m, size);
	float inside = smoothstep(0.0, 0.5, depth - clouds * 0.55 * smoothstep(size.x, size.x * 0.4, depth) + 0.12);
	inside *= 1.0 - smoothstep(caught - 1.2, caught, length(m) + clouds);
	inside *= smoothstep(clouds * 0.5, clouds * 0.5 + 0.35, left);
	float wide = crack * (0.45 + 0.9 * under) * left;
	float in_crack = exp(-pow(gap / max(wide, 0.01), 2.0));
	float light = exp(-gap / max(wide * 2.6, 0.01)) * (0.25 + 0.75 * under) * left;
	float small = exp(-pow(fine / 0.05, 2.0)) * under * left * 0.5;
	// The edge burns too.
	float rim = exp(-pow((depth - 0.18 - clouds * 0.4) / 0.2, 2.0)) * left;
	float heat = max(max(in_crack * (0.5 + 0.55 * under), small), rim * (0.45 + 0.35 * under));
	vec3 crust = ink_color.rgb * (0.18 + clouds * 0.42);
	vec3 color = crust * scorch + glow_color.rgb * light * 0.42;
	vec4 fire = burn(heat, clamp(max(in_crack, max(small, rim)), 0.0, 1.0));
	ALBEDO = (color * (1.0 - fire.a) + fire.rgb) * inside;
	ALPHA = clamp(scorch * (1.0 - fire.a) + fire.a, 0.0, 1.0) * inside;
}
