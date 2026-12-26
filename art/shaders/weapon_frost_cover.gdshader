shader_type spatial;
// The ice the ice sword leaves on an enemy while it is slowed (material_overlay on the meshes of its body, see
// weapon_fx_manager.gd): a clear layer with bright rims, thin white veins and darker blue hollows, through which
// its shape and its armour still show. The full freeze of Ice Lotus is thicker and paler (enemy_freeze.gdshader).
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 rim_color : source_color = vec4(0.93, 0.98, 1.0, 1.0);
uniform vec4 ice_color : source_color = vec4(0.322, 0.663, 1.0, 1.0);
uniform vec4 hollow_color : source_color = vec4(0.055, 0.227, 0.698, 1.0);
uniform float wash : hint_range(0.0, 1.0) = 0.42;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.75;
uniform float vein_strength : hint_range(0.0, 1.0) = 0.45;
uniform float rim_power = 2.4;
// Patches of ice a metre.
uniform float scale = 0.42;

varying vec3 local;
varying vec3 facing;

void vertex() {
	local = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	facing = abs((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = facing / max(facing.x + facing.y + facing.z, 0.001);
	vec3 n = (texture(noise_tex, local.zy * scale).rgb * w.x + texture(noise_tex, local.xz * scale).rgb * w.y
			+ texture(noise_tex, local.xy * scale).rgb * w.z);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float vein = smoothstep(0.62, 0.85, n.g) * vein_strength;
	float hollow = smoothstep(0.55, 0.3, n.r);
	vec3 c = mix(ice_color.rgb, hollow_color.rgb, hollow * 0.8);
	float bright = clamp(rim * rim_strength + vein, 0.0, 1.0);
	ALBEDO = mix(c, rim_color.rgb, bright);
	ALPHA = clamp(wash * mix(0.8, 1.25, hollow) + bright * 0.75, 0.0, 0.92);
}
