shader_type spatial;
// The dark over a dark map: one full-screen quad with a soft hole at each light. The light is looked
// up where the view ray of the pixel meets the ground, so no depth texture is read and it runs on the
// Compatibility renderer. Opaque things lie under it; its low render priority puts every transparent
// effect (telegraphs, fire, eyes, rings) on top of it.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Palette dark_point_dark: the alpha is how much of the ground the dark takes away.
uniform vec4 dark_color : source_color = vec4(0.02, 0.012, 0.045, 0.56);
// Metres the edge of a light takes to fade into the dark, inside its radius.
uniform float edge_m = 1.6;
// Extra dark at the edge of the screen.
uniform float vignette : hint_range(0.0, 1.0) = 0.12;
// Set by DarknessRule: x, z on the ground, radius.
uniform vec4 lights[16];
uniform int light_count = 0;
uniform float strength = 1.0;

varying vec3 ray_near;
varying vec3 ray_far;

void vertex() {
	vec2 at = VERTEX.xy;
	POSITION = vec4(at, 1.0, 1.0);
	vec4 a = INV_PROJECTION_MATRIX * vec4(at, 0.9, 1.0);
	vec4 b = INV_PROJECTION_MATRIX * vec4(at, 0.1, 1.0);
	ray_near = (INV_VIEW_MATRIX * vec4(a.xyz / a.w, 1.0)).xyz;
	ray_far = (INV_VIEW_MATRIX * vec4(b.xyz / b.w, 1.0)).xyz;
}

void fragment() {
	vec3 ray = ray_far - ray_near;
	float lit = 0.0;
	if (abs(ray.y) > 0.0001) {
		vec2 ground = (ray_near - ray * (ray_near.y / ray.y)).xz;
		for (int i = 0; i < light_count; i++) {
			vec2 off = ground - lights[i].xy;
			float square = dot(off, off);
			// Most of the picture lies outside most of the lights.
			if (square < lights[i].z * lights[i].z) {
				lit = max(lit, smoothstep(0.0, edge_m, lights[i].z - sqrt(square)));
			}
		}
	}
	float rim = vignette * smoothstep(0.35, 0.95, length(SCREEN_UV - 0.5) * 1.3);
	ALBEDO = dark_color.rgb;
	ALPHA = clamp(dark_color.a + rim, 0.0, 1.0) * (1.0 - lit) * strength;
}
