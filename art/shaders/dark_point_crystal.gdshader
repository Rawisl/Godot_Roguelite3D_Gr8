shader_type spatial;
// The crystal in the middle of the dark point map. The paint of each facet is in the corners of the mesh, deep at the
// foot and pale at the tip; behind it stands a light, and cracks, that shift from facet to facet as the eye moves.
// Alpha of the corners: how much of that light a piece shows. The loose shards have none.
// The light is found in the space of the model, so the crystal may stand anywhere but must not be turned.
// It is a light, so it lies over the dark of the map (darkness.gdshader) as fire does: drawn with the see-through things,
// though nothing shows through it.
render_mode unshaded, depth_draw_always;

uniform float brightness : hint_range(0.0, 2.0) = 0.9;
// The light inside: its middle in metres from the foot, how flat its height counts, and how wide it is.
uniform vec4 light_color : source_color = vec4(0.67, 0.93, 1.0, 1.0);
uniform vec3 light_middle = vec3(0.0, 1.75, 0.0);
uniform float light_squeeze : hint_range(0.05, 1.0) = 0.35;
uniform float light_width : hint_range(0.05, 1.5) = 0.36;
uniform float light_strength : hint_range(0.0, 2.0) = 0.62;
// The light swells and sinks by this share, once every so many seconds.
uniform float breath : hint_range(0.0, 0.5) = 0.12;
uniform float breath_time = 4.0;
// Cracks in the crystal, flat as it splits: metres they lie behind the facet, how many to the metre and how plain.
uniform vec4 crack_color : source_color = vec4(0.8, 0.97, 1.0, 1.0);
uniform float crack_depth : hint_range(0.0, 1.0) = 0.22;
uniform float crack_scale : hint_range(0.2, 4.0) = 1.1;
uniform float crack_width : hint_range(0.0, 0.1) = 0.022;
uniform float crack_strength : hint_range(0.0, 1.0) = 0.22;
// How much a facet bends the line of sight, as the ratio of air to crystal.
uniform float bend : hint_range(0.4, 1.0) = 0.72;

const float GAMMA = 2.2;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

// One family of parallel cracks across lean, each fading out along its length.
float split(vec3 p, vec3 lean, float shift) {
	float at = dot(p, lean) * crack_scale + shift;
	float line = 1.0 - smoothstep(0.0, crack_width, abs(fract(at) - 0.5));
	float row = floor(at) * 2.4 + shift;
	return line * smoothstep(0.1, 0.8, sin(dot(p, lean.zxy) * 3.1 + row) * sin(dot(p, lean.yzx) * 2.3 + row * 1.7));
}

void fragment() {
	vec3 ray = mat3(INV_VIEW_MATRIX) * -VIEW;
	vec3 facet = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 way = refract(ray, facet, bend);
	// How near the bent line of sight passes to the middle of the light.
	vec3 squeeze = vec3(1.0, light_squeeze, 1.0);
	vec3 from = (spot - light_middle) * squeeze;
	vec3 along = normalize(way * squeeze);
	float near = length(from - along * dot(from, along)) / light_width;
	float lit = exp(-near * near) * light_strength * (1.0 + breath * sin(TIME * TAU / breath_time));
	vec3 deep = spot + way * crack_depth;
	float crack = max(split(deep, vec3(0.62, 0.74, 0.26), 0.3), max(split(deep, vec3(-0.71, 0.55, 0.44), 1.7), split(deep, vec3(0.18, 0.5, -0.85), 4.1)));
	// Light adds up in linear light; the corners and the screen are not.
	vec3 color = pow(COLOR.rgb, vec3(GAMMA)) * brightness;
	color += pow(light_color.rgb, vec3(GAMMA)) * lit * COLOR.a;
	color += pow(crack_color.rgb, vec3(GAMMA)) * crack * crack_strength * COLOR.a;
	ALBEDO = pow(color, vec3(1.0 / GAMMA));
	ALPHA = 1.0;
}
