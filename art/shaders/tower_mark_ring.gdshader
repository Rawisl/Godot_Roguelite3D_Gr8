shader_type spatial;
// The ring under an enemy marked by the Ten Chi Diem card: four arcs, one lit per stack, with a tick
// pointing in between them. Flat quad, one MultiMesh instance per enemy. INSTANCE_CUSTOM.x is the
// share of the full mark (0..1), .y the opacity.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform float arcs = 4.0;

varying vec2 v_mark;

void vertex() {
	v_mark = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = fract(atan(p.y, p.x) / TAU + 1.0) * arcs;
	float inside_arc = abs(fract(turn) - 0.5);
	float arc = (1.0 - smoothstep(0.40, 0.44, inside_arc)) * smoothstep(0.72, 0.76, r) * (1.0 - smoothstep(0.92, 0.96, r));
	float tick = smoothstep(0.46, 0.475, inside_arc) * smoothstep(0.55, 0.6, r) * (1.0 - smoothstep(0.94, 0.98, r));
	float lit = step(floor(turn) + 0.5, v_mark.x * arcs);
	ALBEDO = ring_color.rgb * mix(0.45, 1.25, max(lit, tick));
	ALPHA = clamp(arc * mix(0.35, 1.0, lit) + tick, 0.0, 1.0) * v_mark.y * ring_color.a;
}
