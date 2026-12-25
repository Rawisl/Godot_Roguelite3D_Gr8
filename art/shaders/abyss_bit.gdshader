shader_type spatial;
// One spark or chip (AbyssSparks): the particle's own colour on flat facets.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float brightness : hint_range(0.0, 4.0) = 1.3;
// 0 for a spark, which is all light; 1 for a chip, whose faces differ.
uniform float faceted : hint_range(0.0, 1.0) = 0.0;

varying vec3 facet;

void vertex() {
	facet = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float lit = 0.35 + 0.65 * clamp(0.5 + 0.5 * dot(normalize(facet), normalize(vec3(0.35, 0.85, 0.4))), 0.0, 1.0);
	ALBEDO = COLOR.rgb * brightness * mix(1.0, lit, faceted);
}
