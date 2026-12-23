shader_type spatial;
// Links of the Chained Dragon's chains, drawn as a MultiMesh: plain iron, or iron that glows while it is hauled at, a
// few links brighter than the rest.

uniform vec4 iron_color : source_color = vec4(0.5, 0.26, 0.14, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.3, 0.06, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
// How many links lie from one bright one to the next.
uniform float bright_gap = 5.0;
uniform float glow = 1.5;
// Set per mesh, 0 to 1.
uniform float heat = 0.0;

varying float index;

void vertex() {
	index = float(INSTANCE_ID);
}

void fragment() {
	// The bright links wander along the chain as it heats up.
	float bright = pow(0.5 + 0.5 * cos((index / bright_gap - heat * 2.0) * 6.2831853), 4.0);
	ALBEDO = iron_color.rgb;
	ROUGHNESS = roughness;
	EMISSION = hot_color.rgb * heat * (0.3 + bright) * glow;
}
