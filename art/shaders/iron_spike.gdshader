shader_type spatial;
// Spikes of iron out of the ground (IronSpikes): dark in the body, rust where the light falls, red-hot along their edges.
// COLOR falls to 0 toward each edge of a face, UV.y is the height.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform vec4 body_color : source_color = vec4(0.14, 0.075, 0.05, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.5, 0.26, 0.14, 1.0);
uniform float edge_width : hint_range(0.0, 0.5) = 0.13;
// Set by the script, 1 to 0 as they cool.
uniform float heat = 1.0;

varying vec3 facet;

void vertex() {
	facet = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float lit = clamp(0.5 + 0.5 * dot(normalize(facet), normalize(vec3(0.35, 0.85, 0.4))), 0.0, 1.0);
	vec3 color = mix(body_color.rgb * 0.7, sheen_color.rgb, lit * lit * mix(0.35, 1.0, UV.y));
	// Its cutting edges only, and those hottest at the point; the foot glows out of the ground it stands in.
	float edge = 1.0 - smoothstep(edge_width * 0.2, edge_width, min(COLOR.r, min(COLOR.g, COLOR.b)));
	edge *= smoothstep(0.12, 0.7, UV.y);
	float foot = 1.0 - smoothstep(0.0, 0.32, UV.y);
	color = mix(color, glow_color.rgb, clamp((edge * 0.9 + foot * foot * 0.9) * heat, 0.0, 1.0));
	ALBEDO = mix(color, core_color.rgb, edge * smoothstep(0.6, 1.0, heat) * smoothstep(0.6, 1.0, UV.y));
}
