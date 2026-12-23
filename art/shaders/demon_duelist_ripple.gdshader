shader_type spatial;
// A ring running out from a point in the air (parry_ripple.gd). Faces the camera at the quad's own size.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Set by the script: 0 to 1 over its run, and how bright the middle flashes.
uniform float share = 0.0;
uniform float flash = 1.0;
uniform float ring_width : hint_range(0.02, 0.5) = 0.16;
// Metres it is drawn toward the camera, so the body it is at does not hide it.
uniform float toward_camera = 0.6;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float out_to = mix(0.15, 0.95, 1.0 - (1.0 - share) * (1.0 - share));
	float wide = ring_width * (1.0 - share * 0.6);
	float off = abs(r - out_to + wide * 0.5) / (wide * 0.5);
	float ring = 1.0 - smoothstep(0.6, 1.0, off);
	float hot = 1.0 - smoothstep(0.0, 0.5, off);
	float spot = (1.0 - smoothstep(0.0, 0.4, r)) * (1.0 - smoothstep(0.0, 0.45, share)) * flash;
	vec3 color = mix(ink_color.rgb, glow_color.rgb, 1.0 - smoothstep(0.55, 1.0, off));
	ALBEDO = mix(color, core_color.rgb, max(hot * (1.0 - share), spot));
	ALPHA = max(ring * (1.0 - share * share), spot);
}
