shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// The portal a chest falls out of: a disc that always faces the camera, with a swirl turning in it, a
// bright rim and a soft edge. open runs from 0 (gone) to 1 (fully open).

uniform vec4 core_color : source_color = vec4(0.2, 0.07, 0.55, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.7, 1.0, 1.0);
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float spin_speed = 1.6;
uniform float arms = 3.0;
uniform float brightness = 1.2;

void vertex() {
	// Face the camera: keep the position of the node, take the rotation of the view.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float edge = open * 1.02;
	float disc = smoothstep(edge, edge - 0.12, r);
	float swirl = 0.5 + 0.5 * sin(angle * arms + r * 7.0 - TIME * spin_speed);
	float swirl2 = 0.5 + 0.5 * sin(angle * (arms + 2.0) - r * 11.0 + TIME * spin_speed * 0.7);
	float rim = smoothstep(edge - 0.22, edge - 0.04, r) * disc;
	float arm = pow(swirl, 3.0) * 0.8 + pow(swirl2, 4.0) * 0.4;
	// A deep core with bright arms turning in it, and a bright rim.
	vec3 colour = core_color.rgb * (0.6 + 0.8 * (1.0 - r)) + rim_color.rgb * arm * (0.3 + 0.7 * r);
	colour = mix(colour, rim_color.rgb * 1.2, rim);
	ALBEDO = colour * brightness;
	ALPHA = disc;
}
