shader_type spatial;
// A hoop of light of Eclipse, on a torus: the rings that stand in the air as the space falls in, the orbits of
// the charge ball and the broken arc round the ward. `gaps` cuts that many pieces out of it, `spin` (radians)
// turns the light round it, `fade` dims it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 ring_color : source_color = vec4(1.0, 0.71, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform float gaps = 0.0;
uniform float spin = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_at;

void vertex() {
	v_at = VERTEX;
}

void fragment() {
	float turn = atan(v_at.z, v_at.x + 0.00001) / TAU;
	float lit = 0.35 + 0.65 * pow(fract(turn * 2.0 - spin / TAU), 3.0);
	float kept = gaps > 0.0 ? step(0.32, fract(turn * gaps - spin * 0.05)) : 1.0;
	ALBEDO = mix(ring_color.rgb, core_color.rgb, pow(lit, 4.0)) * lit * kept * fade;
	ALPHA = 1.0;
}
