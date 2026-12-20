shader_type spatial;
// Crystal shard of the Arcane Singularity, one instance of a stretched diamond mesh. Dark violet body
// with a glowing violet-white outline and a hot tip; the instance colour shifts its brightness a little.
// Opaque and unlit, so the black core hides the shards behind it.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 body_color : source_color = vec4(0.14, 0.03, 0.34, 1.0);
uniform vec4 edge_color : source_color = vec4(0.85, 0.5, 1.0, 1.0);
uniform vec4 tip_color : source_color = vec4(1.0, 0.92, 1.0, 1.0);
uniform float rim_power = 2.0;
uniform float glow = 1.2;

varying float tip;

void vertex() {
	// The mesh is a diamond a metre tall: its ends are the tips.
	tip = smoothstep(0.3, 0.5, abs(VERTEX.y));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	vec3 col = mix(body_color.rgb, edge_color.rgb, rim);
	col = mix(col, tip_color.rgb, tip * 0.8);
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * COLOR.rgb * glow, vec3(0.0), vec3(3.0));
}
