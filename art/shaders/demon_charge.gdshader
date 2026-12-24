shader_type spatial;
// Energy a demon gathers (DemonCharge): a swelling core with streaks running into it. Faces the camera at the quad's own
// size, whatever the scale of the bone or part it hangs on.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script.
uniform float share = 0.0;
uniform float spin = 0.0;
uniform float fade = 1.0;
uniform float streaks = 11.0;
// Metres it is drawn toward the camera, so the body it hangs on does not hide it.
uniform float toward_camera = 0.35;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float size = mix(0.12, 0.42, share);
	float ball = 1.0 - smoothstep(size * 0.55, size, r);
	float hot = 1.0 - smoothstep(0.0, size * 0.7, r);
	float rim = (1.0 - smoothstep(size, size + 0.1, r)) * (1.0 - ball);
	float a = atan(p.y, p.x) / 6.2831853;
	float cell = floor(a * streaks);
	float shift = fract(sin(cell * 91.7) * 437.5);
	float thin = 1.0 - smoothstep(0.05, 0.22, abs(fract(a * streaks) - 0.5));
	// Each streak starts at the rim and runs inward.
	float head = fract(r * 0.9 + spin + shift);
	float streak = thin * smoothstep(0.6, 0.95, head) * (1.0 - smoothstep(0.75, 1.0, r)) * smoothstep(size, size + 0.1, r);
	vec3 color = mix(glow_color.rgb, core_color.rgb, hot);
	color = mix(color, ink_color.rgb, rim * 0.7);
	ALBEDO = color;
	ALPHA = max(max(ball, rim * 0.5), streak * mix(0.4, 0.9, share)) * fade;
}
