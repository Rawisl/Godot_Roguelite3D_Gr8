shader_type spatial;
// Energy gathering, in a soft look (DemonCharge and the heart of the Demon Lord): a ball of fire that turns in itself, with
// wisps drawn into it. The same values as demon_charge.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script.
uniform float share = 0.0;
uniform float spin = 0.0;
uniform float fade = 1.0;
// Metres it is drawn toward the camera, so the body it hangs on does not hide it.
uniform float toward_camera = 0.35;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy * 1.25, 0.0), 1.0);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.1;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	// Wound round its middle, faster the nearer.
	float wound = a + spin * 0.12 + 0.35 / (r + 0.35);
	float swirl = wisp(vec2(wound * 2.0, r * 0.45 + spin * 0.22)) * 0.55 + billow(vec2(wound * 1.0, r * 0.7 + spin * 0.35)) * 0.45;
	float size = mix(0.16, 0.5, share);
	float ball = 1.0 - r / size + (swirl - 0.5) * 0.75;
	float halo = pow(max(1.0 - r, 0.0), 3.0) * share * 0.7;
	float drawn = smoothstep(0.66, 0.95, swirl) * smoothstep(size * 0.6, size, r) * (1.0 - smoothstep(0.55, 1.0, r)) * mix(0.35, 0.9, share);
	float heat = clamp(ball * 0.95 + (1.0 - smoothstep(0.0, size * 0.5, r)) * 0.4, 0.0, 1.0);
	float seen = smoothstep(0.0, 0.5, ball);
	ALBEDO = (burning(heat, ink_color.rgb, glow_color.rgb, core_color.rgb) * seen + glow_color.rgb * (halo + drawn)) * fade;
	ALPHA = clamp(seen * 0.55 + drawn * 0.25, 0.0, 1.0) * fade;
}
