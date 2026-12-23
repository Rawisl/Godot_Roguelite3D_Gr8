shader_type spatial;
render_mode specular_disabled;

// The ash plain: drifts and ripples, the two trampled trenches the enemy comes down, and cracks
// where the fire under it shows. Light from the glow map, like the cave's rock.

uniform vec4 ash_dark : source_color = vec4(0.17, 0.13, 0.125, 1.0);
uniform vec4 ash_light : source_color = vec4(0.36, 0.29, 0.26, 1.0);
uniform vec4 trench : source_color = vec4(0.12, 0.08, 0.072, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.34, 0.04, 1.0);
uniform vec4 rock : source_color = vec4(0.13, 0.09, 0.09, 1.0);
// What the far land melts into: the sky's horizon.
uniform vec4 horizon : source_color = vec4(0.36, 0.1, 0.045, 1.0);
// Straight pieces of the lanes as (from x, from z, to x, to z).
uniform vec4 lane_segments[12];
uniform int lane_count = 0;
uniform sampler2D grain_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_map : filter_linear, repeat_disable;
uniform vec4 glow_rect = vec4(-56.0, -56.0, 112.0, 112.0);

varying vec3 world_position;
varying float up;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y;
}

void fragment() {
	vec2 point = world_position.xz;
	float patches = value_noise(point * 0.09);
	float grit = value_noise(point * 1.9);
	float grain = dot(texture(grain_map, point / 6.0).rgb, vec3(0.299, 0.587, 0.114)) / 0.33;
	vec3 color = mix(ash_dark.rgb, ash_light.rgb, smoothstep(0.28, 0.78, patches) * 0.85 + grit * 0.15);
	float drift = smoothstep(0.45, 0.75, value_noise(point * 0.055 + 11.0));
	float ripple = sin(point.x * 0.9 + point.y * 2.1 + value_noise(point * 0.23) * 6.0);
	color *= 1.0 + drift * 0.14 * smoothstep(0.2, 0.9, ripple) - 0.05 * drift;
	color *= mix(1.0, grain, 0.3);

	float near = 1000.0;
	for (int i = 0; i < lane_count; i++) {
		vec2 from = lane_segments[i].xy;
		vec2 along = lane_segments[i].zw - from;
		float t = clamp(dot(point - from, along) / dot(along, along), 0.0, 1.0);
		near = min(near, length(point - from - along * t));
	}
	float off = near + (value_noise(point * 0.55) - 0.5) * 1.8;
	float dug = 1.0 - smoothstep(3.0, 3.9, off);
	float rut = 1.0 - smoothstep(0.1, 0.32, abs(off - 1.25));
	color = mix(color, trench.rgb * (0.8 + 0.4 * grit) * mix(1.0, grain, 0.5), dug * 0.9);
	color *= 1.0 - rut * dug * 0.3;
	// The spoil thrown up along each trench.
	color += ash_light.rgb * 0.28 * (1.0 - smoothstep(0.0, 0.7, abs(off - 4.4)));

	float field = smoothstep(0.6, 0.82, value_noise(point * 0.075 + 31.0));
	float line = abs(value_noise(point * 0.5) - value_noise(point * 0.9 + 7.0) * 0.8 - 0.1);
	vec3 shine = ember.rgb * (1.0 - smoothstep(0.0, 0.035, line)) * field * (1.0 - dug) * 0.75;

	// Rising ground shows its rock in bands, the steepest most.
	float rise = smoothstep(0.6, 6.0, world_position.y);
	float steep = max(1.0 - smoothstep(0.62, 0.95, up), rise * 0.45);
	float band = 0.75 + 0.35 * value_noise(vec2(world_position.y * 1.3, (point.x + point.y) * 0.06));
	color = mix(color, rock.rgb * band, steep);
	// Fire runs in the folds between the ridges.
	float fold = 1.0 - smoothstep(0.0, 0.03, abs(value_noise(point * 0.06 + 3.0) - 0.5));
	shine += ember.rgb * fold * smoothstep(3.0, 7.0, world_position.y) * (1.0 - smoothstep(9.0, 16.0, world_position.y)) * 0.6;

	vec2 spot = (point - glow_rect.xy) / glow_rect.zw;
	vec2 inside = step(vec2(0.0), spot) * step(spot, vec2(1.0));
	vec3 glow = texture(glow_map, spot).rgb * inside.x * inside.y;
	float away = smoothstep(95.0, 200.0, length(point - vec2(-3.0, 0.0)));
	ALBEDO = (color + glow * 0.2) * (1.0 - away);
	ROUGHNESS = 1.0;
	EMISSION = mix(color * glow * 1.4 + glow * 0.04 + shine, horizon.rgb, away);
}
