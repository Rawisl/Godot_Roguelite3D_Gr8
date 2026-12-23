shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// The cave's roof and the walls that reach it. Only perspective cameras (the chase view) see them:
// the game's orthographic cameras look down from outside the cave and would have nothing else.
// Unshaded, with its own light, since the sun has no way in. Deep blue stone under broad sheets of
// frost, thin glowing seams, and ice hanging from it that brightens toward its tips.

uniform vec4 rock_dark : source_color = vec4(0.035, 0.07, 0.125, 1.0);
uniform vec4 rock_light : source_color = vec4(0.1, 0.19, 0.3, 1.0);
uniform vec4 frost : source_color = vec4(0.27, 0.46, 0.62, 1.0);
uniform vec4 ice_root : source_color = vec4(0.13, 0.27, 0.43, 1.0);
uniform vec4 ice_tip : source_color = vec4(0.66, 0.9, 1.0, 1.0);
uniform vec4 vein : source_color = vec4(0.3, 0.78, 0.98, 1.0);
uniform vec4 daylight : source_color = vec4(1.0, 0.82, 0.55, 1.0);
// Where the shaft the fox came down opens: x, z, radius.
uniform vec3 shaft_mouth = vec3(-48.0, 4.5, 4.0);
// Above 0 the surface is a crystal of this brightness.
uniform float crystal = 0.0;
// Above 0 the surface is hanging ice.
uniform float ice = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// An orthographic camera: fold every triangle to a point, so nothing is drawn.
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float facing = 0.5 + 0.5 * dot(normalize(world_normal), normalize(vec3(0.35, -0.75, 0.45)));
	// COLOR.r is one tone per facet: just enough for the rock to read as cut planes.
	float tone = clamp(facing * 0.85 + (COLOR.r - 0.5) * 0.16, 0.0, 1.0);
	if (crystal > 0.0) {
		ALBEDO = vein.rgb * (0.4 + tone) * crystal;
	} else if (ice > 0.0) {
		// COLOR.g runs from the root (0) to the tip (1).
		vec3 color = mix(ice_root.rgb, ice_tip.rgb, COLOR.g * COLOR.g);
		ALBEDO = color * (0.6 + 0.55 * tone);
	} else {
		vec2 point = world_position.xz + world_position.y * 0.35;
		vec3 color = mix(rock_dark.rgb, rock_light.rgb, tone);
		float sheet = value_noise(point * 0.09) * 0.7 + value_noise(point * 0.31 + 5.0) * 0.3;
		color = mix(color, frost.rgb * (0.55 + 0.5 * tone), smoothstep(0.55, 0.78, sheet) * 0.75);
		float seam = 1.0 - smoothstep(0.0, 0.014, abs(value_noise(point * 0.13 + 3.0) - 0.5));
		color += vein.rgb * seam * smoothstep(0.55, 0.85, value_noise(point * 0.05 + 17.0)) * 0.45;
		// The top of the dome sinks into the dark, so the roof has depth.
		color *= mix(1.0, 0.55, smoothstep(13.0, 23.0, world_position.y));
		float away = length(world_position.xz - shaft_mouth.xy);
		float open = 1.0 - smoothstep(shaft_mouth.z * 0.55, shaft_mouth.z, away);
		float halo = 1.0 - smoothstep(shaft_mouth.z, shaft_mouth.z * 3.0, away);
		color += daylight.rgb * halo * halo * 0.14;
		ALBEDO = mix(color, daylight.rgb, open * step(8.0, world_position.y));
	}
}
