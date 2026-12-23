shader_type spatial;
// Fire and smoke behind a falling meteor of the Black Dragon, on a cone whose wide end sits on the rock.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.02, 0.13, 1.0);
uniform float flow = 0.0;
// Metres of the cone.
uniform float length = 5.0;

varying float up;

void vertex() {
	up = VERTEX.y / length + 0.5;
}

void fragment() {
	float tongues = 0.5 + 0.25 * sin(UV.x * 37.7 + up * 9.0 - flow * 3.0) + 0.25 * sin(UV.x * 18.85 - up * 14.0 + flow * 2.0);
	float cold = up + (tongues - 0.5) * 0.35;
	vec3 color = mix(core_color.rgb, glow_color.rgb, smoothstep(0.08, 0.35, cold));
	ALBEDO = mix(color, ink_color.rgb, smoothstep(0.35, 0.75, cold));
	ALPHA = (1.0 - smoothstep(0.55, 1.0, cold)) * 0.85;
}
