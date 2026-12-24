shader_type spatial;
// Steel on steel, or power let go, at a point in the air (parry_ripple.gd): rays that shoot out and thin, a thin front
// running ahead of them that breaks apart, a short flash in the middle. Faces the camera at the quad's own size.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Set by the script: 0 to 1 over its run, and how bright the middle flashes.
uniform float share = 0.0;
uniform float flash = 1.0;
uniform float rays = 22.0;
uniform float ring_width : hint_range(0.01, 0.3) = 0.045;
// Metres it is drawn toward the camera, so the body it is at does not hide it.
uniform float toward_camera = 0.6;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy, 0.0), 1.0);
}

float hash(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float round_at = (atan(p.y, p.x) / 6.2831853 + 0.5) * rays;
	float id = floor(round_at);
	float chance = hash(id + 3.0);
	float run = 1.0 - (1.0 - share) * (1.0 - share);
	// A ray: a splinter that is long at first, then runs out after the front.
	float far = mix(0.35, 0.95, chance) * mix(0.35, 1.0, run);
	float near = far * run * 0.92;
	float along = clamp((r - near) / max(far - near, 0.001), 0.0, 1.0);
	float aside = abs(fract(round_at) - 0.5) * 2.0;
	float ray = step(near, r) * step(r, far) * step(aside, (1.0 - along) * mix(0.25, 0.6, chance) * (1.0 - share)) * step(0.3, chance);
	float front = run * 0.94;
	float ring = (1.0 - smoothstep(ring_width * 0.4, ring_width * (1.0 - share * 0.5), abs(r - front))) * step(share * 1.15, hash(id * 1.7 + 9.0) + 0.15);
	float spot = (1.0 - smoothstep(0.0, 0.32, r)) * (1.0 - smoothstep(0.0, 0.4, share)) * flash;
	vec3 color = mix(glow_color.rgb * 1.5, core_color.rgb, max(ray * (1.0 - along * 0.7), spot));
	ALBEDO = color;
	ALPHA = clamp(max(max(ray, ring * (1.0 - share) * 0.8), spot), 0.0, 1.0);
}
