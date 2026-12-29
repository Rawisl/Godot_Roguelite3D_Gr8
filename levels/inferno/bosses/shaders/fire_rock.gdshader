shader_type spatial;
// Black rock with fire in its cracks, hottest at the foot.
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float vein = abs(sin(at.x * 11.0 + sin(at.y * 9.0) * 1.7) * cos(at.z * 10.0 + at.y * 7.0));
	float heat = smoothstep(0.3, 0.0, vein) * (1.0 - at.y * 0.7) + smoothstep(0.35, 0.0, at.y) * 0.8;
	ALBEDO = vec3(0.13, 0.09, 0.09);
	ROUGHNESS = 1.0;
	EMISSION = mix(vec3(0.9, 0.14, 0.02), vec3(1.0, 0.7, 0.2), heat * 0.6) * heat * 1.5;
}
