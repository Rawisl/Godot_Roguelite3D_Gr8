shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

// The last daylight, falling down the shaft the fox came down.

uniform vec4 light : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float strength = 0.075;

varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float rays = 0.75 + 0.25 * sin(UV.x * 90.0 + TIME * 0.35) * sin(UV.x * 37.0 - TIME * 0.2);
	float fade = smoothstep(0.2, 3.5, height) * (1.0 - smoothstep(10.0, 24.0, height));
	ALBEDO = light.rgb * strength * pow(facing, 1.6) * rays * fade;
}
