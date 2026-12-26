shader_type spatial;
// The line a crystal feeds the crystal golem's shell through (mana_link.gd): a thin glowing cord with beads of
// light running along it to the boss. The mesh is a cylinder one metre high, stretched from the crystal to the boss.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 cord_color : source_color = vec4(0.2, 0.42, 1.0, 0.9);
uniform vec4 bead_color : source_color = vec4(0.86, 0.98, 1.0, 1.0);
uniform float energy = 1.3;
// How many times wider than the cord a bead is.
uniform float bead_width = 3.2;
// Set by mana_link.gd: beads on the line, how far they have run, how much of the line is drawn and how strong it is.
uniform float beads = 4.0;
uniform float flow = 0.0;
uniform float reach = 1.0;
uniform float strength = 1.0;

varying float along;
varying float bead;

void vertex() {
	along = VERTEX.y + 0.5;
	bead = pow(1.0 - abs(fract(along * beads - flow) - 0.5) * 2.0, 4.0);
	VERTEX.xz *= 1.0 + bead * (bead_width - 1.0);
}

void fragment() {
	if (along > reach) {
		discard;
	}
	vec4 color = mix(cord_color, bead_color, bead);
	float edge = clamp(dot(normalize(NORMAL), VIEW) * 1.4, 0.0, 1.0);
	ALBEDO = color.rgb * energy;
	ALPHA = color.a * mix(0.35, 1.0, edge) * strength;
}
