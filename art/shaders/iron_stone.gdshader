shader_type spatial;
// Earth, stone and iron spikes a blow of the Chained Dragon throws up. Lit by the lights of the level like the ground they
// come from, grained in three directions, rusty or stony by its colours, red-hot at the foot while it is fresh. UV.y is the
// height on the piece.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 stone_color : source_color = vec4(0.27, 0.23, 0.22, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.52, 0.45, 0.42, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform float grain_scale = 0.8;
uniform float gloss : hint_range(0.0, 1.0) = 0.08;
uniform float rough : hint_range(0.0, 1.0) = 0.95;
// How far up its foot glows, and how strongly.
uniform float foot : hint_range(0.0, 1.0) = 0.4;
uniform float foot_heat : hint_range(0.0, 3.0) = 1.0;
// Set by the script, 1 to 0 as it cools.
uniform float heat = 1.0;

varying vec3 own;
varying vec3 facing;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	own = VERTEX * size + MODEL_MATRIX[3].xyz * 0.37;
	facing = abs(NORMAL);
}

void fragment() {
	vec3 share = facing / (facing.x + facing.y + facing.z);
	vec4 grain = texture(noise_texture, own.zy * grain_scale) * share.x + texture(noise_texture, own.xz * grain_scale) * share.y + texture(noise_texture, own.xy * grain_scale) * share.z;
	float pale = smoothstep(0.35, 0.85, grain.r * 0.55 + grain.a * 0.45);
	vec3 color = mix(stone_color.rgb * 0.75, sheen_color.rgb, pale);
	// Dirt lies in its hollows.
	color *= mix(0.55, 1.05, smoothstep(0.1, 0.6, grain.g));
	ALBEDO = color;
	ROUGHNESS = mix(rough, rough * 0.7, pale);
	SPECULAR = gloss;
	float low = 1.0 - smoothstep(0.0, foot, UV.y + (grain.r - 0.5) * 0.35);
	float hot = low * heat * smoothstep(0.75 - heat * 0.7, 1.0, grain.a * 0.5 + grain.g * 0.5 + low * 0.3);
	EMISSION = (glow_color.rgb * hot + core_color.rgb * hot * hot * 0.6) * foot_heat;
}
