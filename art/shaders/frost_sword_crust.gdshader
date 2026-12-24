shader_type spatial;
// The ice on the blade of the ice sword (frost_crust.gd). Each flat face has a shade of its own, from deep blue to
// near white, with darker patches and thin white veins in it, so the blade looks rough and thick.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://art/shaders/frost_sword.gdshaderinc"

// How far the faces' shades lie apart, and how dark and how light the whole of it is.
uniform float contrast : hint_range(0.0, 1.0) = 0.62;
uniform float level = 0.08;

varying vec3 local;
varying vec3 facing;
varying flat float own;
varying flat float crystal;

void vertex() {
	local = VERTEX;
	own = UV2.y;
	crystal = UV2.x;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float face = 0.5 + 0.5 * dot(facing, normalize(vec3(-0.45, 0.62, 0.64)));
	float patch_ = texture(noise_tex, local.xy * 0.9 + local.zz * 0.7).r;
	float vein = smoothstep(0.7, 0.95, texture(noise_tex, local.xy * 1.3 + own).g);
	float edge = 1.0 - smoothstep(0.0, 0.12, min(UV.x, 1.0 - UV.x));
	float light = level + (own - 0.5) * contrast + face * 0.42 + (patch_ - 0.5) * 0.5 + vein * 0.3 + edge * 0.18;
	// The crystals are clearer and pale toward their points.
	light += crystal * (smoothstep(0.3, 1.0, UV.y) * 0.45 + 0.05);
	float glint = pow(0.5 + 0.5 * sin(clock * 2.3 + own * 40.0 + local.y * 4.0), 18.0) * 0.4;
	ALBEDO = ice_ramp(clamp(light + glint, 0.0, 1.0)) * brightness;
}
