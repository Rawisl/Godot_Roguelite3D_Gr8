shader_type spatial;
render_mode cull_back;

// The lift's ropes and the gantry that holds them from the roof. A perspective camera sees them all
// the way up. The game's orthographic cameras have no roof to show, so there the ropes thin away into
// the dark above the lift instead of crossing the stalls behind it.

uniform vec4 color : source_color = vec4(0.52, 0.41, 0.26, 1.0);
// Heights between which the ropes thin away in an orthographic view.
uniform vec2 fade = vec2(5.0, 11.0);

varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		float kept = 1.0 - smoothstep(fade.x, fade.y, height);
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (kept <= dither) {
			discard;
		}
	}
	ALBEDO = color.rgb;
	ROUGHNESS = 1.0;
	EMISSION = color.rgb * 0.12;
}
