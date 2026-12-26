shader_type canvas_item;
// Gold border round a round icon that waits to be pressed: a band between two dark lines with bright runs going round
// on it, and a glow outside. Lengths are shares of the half size of the rect. Several of them drawn one after the other
// are one draw call, so they share the material and turn together.

uniform vec4 gold : source_color = vec4(0.851, 0.580, 0.122, 1.0);
uniform vec4 shine : source_color = vec4(1.0, 0.965, 0.784, 1.0);
uniform vec4 edge : source_color = vec4(0.141, 0.071, 0.020, 1.0);
// Outer side of the band, its width, that of the lines and of the glow.
uniform float radius = 0.77;
uniform float width = 0.075;
uniform float edge_width = 0.02;
uniform float glow_width = 0.22;
uniform float glow_strength = 0.7;
// How many bright runs, and the shares of the way to the next one that their tail and their front take.
uniform float runs = 2.0;
uniform float tail = 0.7;
uniform float front = 0.16;
// How far the runs have come, in radians.
uniform float turned = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float soft = fwidth(far);
	float along = fract((atan(at.y, at.x) - turned) / TAU * runs);
	float head = 1.0 - front;
	float lit = along > head ? 1.0 - smoothstep(head, 1.0, along) : pow(max(along - head + tail, 0.0) / tail, 2.0);
	vec3 tint = mix(gold.rgb, shine.rgb, lit);
	float inner = radius - width;
	float band = smoothstep(inner - soft, inner + soft, far) * (1.0 - smoothstep(radius - soft, radius + soft, far));
	float lined = smoothstep(inner - edge_width - soft, inner - edge_width + soft, far)
			* (1.0 - smoothstep(radius + edge_width - soft, radius + edge_width + soft, far));
	float glow = far > radius ? pow(clamp(1.0 - (far - radius) / glow_width, 0.0, 1.0), 2.0) : 0.0;
	glow *= glow_strength * (0.5 + 0.5 * lit);
	vec3 color = mix(tint, mix(edge.rgb, tint, band), lined);
	COLOR *= vec4(color, max(glow, lined));
}
