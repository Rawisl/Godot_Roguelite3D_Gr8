shader_type spatial;
// Two short pictures of the Sacrifice Hierophant (blood_bloom.gd), each run by share from 0 to 1. waves above 0: that many
// rings on the ground that run out one behind the other. waves 0: a cloud that faces the camera, closes over a body
// and thins out.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
// Set per mesh.
uniform float share = 0.0;
uniform float waves = 0.0;
// The share at which the cloud is thickest.
uniform float closed_at = 0.4;
// How far apart two rings are, and how thick one is, as shares of the reach.
uniform float wave_gap = 0.3;
uniform float wave_width = 0.09;
// Metres the cloud is drawn toward the camera, to stand before the body in it.
uniform float toward_camera = 1.6;

void vertex() {
	if (waves < 0.5) {
		vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
		middle.xyz -= normalize(middle.xyz) * toward_camera;
		POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy, 0.0), 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (waves > 0.5) {
		float head = share * (0.96 + wave_gap * (waves - 1.0));
		// The ring this pixel is nearest to, 0 the first.
		float nearest = clamp(round((head - r) / wave_gap), 0.0, waves - 1.0);
		float off = abs(head - nearest * wave_gap - r) / wave_width;
		float ring = 1.0 - smoothstep(0.7, 1.0, off);
		float hot = 1.0 - smoothstep(0.1, 0.5, off);
		ALBEDO = mix(mix(ink_color.rgb, glow_color.rgb, 1.0 - smoothstep(0.5, 1.0, off)), core_color.rgb, hot);
		ALPHA = ring * (1.0 - smoothstep(0.8, 0.98, r)) * smoothstep(0.04, 0.12, r) * (1.0 - smoothstep(0.8, 1.0, share));
	} else {
		float closing = smoothstep(0.0, closed_at, share);
		float thinning = smoothstep(closed_at + 0.1, 1.0, share);
		float curl = sin(p.x * 6.0 + share * 5.0) * sin(p.y * 5.0 - share * 7.0) + 0.5 * sin(p.x * 11.0 - p.y * 9.0 + share * 9.0);
		float size = mix(0.15, 0.82, closing) + curl * 0.09;
		float body = 1.0 - smoothstep(size - 0.3, size, r + thinning * (0.35 + 0.25 * curl));
		ALBEDO = mix(ink_color.rgb, glow_color.rgb, clamp(0.3 + 0.3 * curl + r * 0.35, 0.0, 1.0));
		ALPHA = body * (1.0 - thinning) * 0.95;
	}
}
