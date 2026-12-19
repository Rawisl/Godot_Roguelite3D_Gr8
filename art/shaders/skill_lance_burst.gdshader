shader_type spatial;
// A burst of magic on a flat plane: an expanding ring with a flash at its centre (ring_amount) and streaks of
// light flying outward (shard_amount). progress (0..1) runs it, fade takes it out.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.95, 0.91, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.36, 1.0, 1.0);
uniform float ring_amount = 1.0;
uniform float shard_amount = 0.0;
uniform int shard_count = 14;
uniform float ring_width = 0.12;
uniform float shard_length = 0.28;
uniform float shard_width = 0.03;
uniform float seed = 0.0;
uniform float progress = 0.0;
uniform float fade = 1.0;

float hash11(float n) {
	return fract(sin(n * 91.3458 + seed) * 47453.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float t = clamp(progress, 0.0, 1.0);
	float grow = 1.0 - pow(1.0 - t, 3.0);
	float ring = smoothstep(ring_width, 0.0, abs(r - grow)) * (1.0 - t);
	float flash = exp(-r * r * 18.0) * pow(1.0 - t, 2.0);
	float shards = 0.0;
	float ang = atan(p.y, p.x);
	for (int i = 0; i < shard_count; i++) {
		float id = float(i);
		float a = (id + hash11(id)) * 6.2831853 / float(shard_count);
		float reach = 0.55 + 0.45 * hash11(id + 11.0);
		float head = grow * reach;
		float tail = max(head - shard_length, 0.0);
		vec2 dir = vec2(cos(a), sin(a));
		float along = dot(p, dir);
		float across = abs(dot(p, vec2(-dir.y, dir.x)));
		float inside = smoothstep(tail - 0.02, tail + 0.02, along) * (1.0 - smoothstep(head - 0.02, head, along));
		shards += inside * smoothstep(shard_width, 0.0, across) * (1.0 - t);
	}
	float k = (ring * ring_amount + flash * ring_amount + shards * shard_amount) * fade * (1.0 - smoothstep(0.92, 1.0, r));
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(flash + shards * 0.6, 0.0, 1.0)) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
