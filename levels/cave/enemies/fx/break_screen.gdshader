// Over the picture while a break is staged: the edges fall into shadow, and the burst whites it out.
shader_type canvas_item;

uniform float shade = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_tint : source_color = vec3(1.0);

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.48)) * vec2(1.25, 1.0);
	float edge = smoothstep(0.22, 0.78, length(p)) * shade;
	float alpha = flash + edge * (1.0 - flash);
	COLOR = vec4(flash_tint * flash / max(alpha, 0.001), alpha);
}
