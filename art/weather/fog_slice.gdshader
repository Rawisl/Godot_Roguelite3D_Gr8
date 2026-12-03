shader_type spatial;
// One slice of the layered fog: a sheet held in front of the camera at a set distance. Only what is
// behind the sheet gets its fog, so stacking sheets at growing distances makes the fog thicken step
// by step from the player out to the mountains, like a volume. The sheet thins out with height so
// peaks rise out of the fog, and inside the clear circle around the commander.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.76, 0.79, 0.83, 0.2);
// Fog fades out between these heights in metres.
uniform float height_full = 8.0;
uniform float height_top = 40.0;
// Clear circle around the commander, as for the near fog.
uniform vec3 clear_centre = vec3(0.0);
uniform float clear_radius = 0.0;
uniform float clear_edge = 6.0;
uniform float clear_keep : hint_range(0.0, 1.0) = 0.1;
// How far the fog has drifted, set by the script so every slice moves together.
uniform vec2 drift = vec2(0.0);
uniform float noise_scale = 0.045;
// Metres over which the sheet fades in where it meets an object, so it never shows a hard line.
uniform float soft_depth = 3.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, scene_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, scene_depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 view_pos = view.xyz / view.w;
	float behind = -view_pos.z + VERTEX.z;
	float soft = clamp(behind / soft_depth, 0.0, 1.0);
	// The ground, character or mountain behind this pixel: the clear circle and the height fade
	// follow it, not the sheet, which may float well above the ground in the top-down view.
	vec3 surface = (INV_VIEW_MATRIX * vec4(view_pos, 1.0)).xyz;

	vec2 p = world_pos.xz * noise_scale + drift;
	float n = noise(p) * 0.65 + noise(p * 2.7 + vec2(world_pos.y * 0.05, 3.1)) * 0.35;
	float lumps = 0.55 + 0.9 * n;

	float height = 1.0 - smoothstep(height_full, height_top, surface.y + (n - 0.5) * 6.0);
	float away = distance(surface.xz, clear_centre.xz);
	float outside = clear_radius > 0.0 ? smoothstep(clear_radius, clear_radius + clear_edge, away) : 1.0;
	float circle = mix(clear_keep, 1.0, outside);

	ALBEDO = color.rgb;
	ALPHA = clamp(color.a * lumps * height * circle * soft, 0.0, 1.0);
}
