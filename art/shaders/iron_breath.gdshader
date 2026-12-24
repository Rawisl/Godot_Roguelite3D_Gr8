shader_type spatial;
// The heart of the Chained Dragon's breath (IronBreath): two tubes of light laid from its mouth to the ground and along it, seen
// through at their rims so that they have none. The smoke and fire round them are particles. UV.x runs from the mouth to the
// end, UV.y round the tube, UV2.x is which tube, 0 the inner. World space.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
// Set by the script. Metres in the world; front and gone 0 to 1 along it.
uniform vec3 mouth = vec3(0.0, 2.0, 0.0);
uniform vec3 touch = vec3(0.0, 0.3, 4.0);
uniform vec3 finish = vec3(0.0, 0.3, 10.0);
uniform float width = 2.8;
uniform float front = 1.0;
uniform float gone = 0.0;
uniform float clock = 0.0;

varying float layer;

vec3 way_at(float t) {
	return mix(mix(mouth, touch, t), mix(touch, finish, t), t);
}

void vertex() {
	layer = UV2.x * 3.0;
	float t = UV.x;
	vec3 at = way_at(t);
	vec3 along = normalize(way_at(t + 0.02) - way_at(t - 0.02));
	vec3 side = normalize(cross(along, vec3(0.0, 1.0, 0.0)));
	vec3 over = cross(side, along);
	float open = mix(0.14, width * 0.5, smoothstep(0.0, 0.8, t));
	float size = open * (0.28 + 0.34 * layer) * (1.0 + 0.12 * sin(t * 17.0 - clock * 30.0 + layer * 2.0) * smoothstep(0.05, 0.3, t));
	float angle = UV.y * 6.2831853;
	vec3 out_of = side * cos(angle) + over * sin(angle) * mix(1.0, 0.6, t);
	at += out_of * size;
	at.y = max(at.y, 0.1);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(out_of, 0.0)).xyz);
}

void fragment() {
	float t = UV.x;
	if (layer > 1.5 || t > front || t < gone) {
		discard;
	}
	float streak = texture(noise_texture, vec2(t * 1.1 - clock * 2.6, UV.y * 1.0 + layer * 0.37)).b;
	float cloud = texture(noise_texture, vec2(t * 2.2 - clock * 3.4, UV.y * 2.0)).g;
	// Nothing at the rim of the tube, all of it where one looks through its middle.
	float deep = pow(abs(dot(normalize(NORMAL), VIEW)), layer < 0.5 ? 1.3 : 2.2);
	float body = deep * smoothstep(0.2, 0.9, streak * 0.7 + cloud * 0.5) * (1.0 - smoothstep(0.55, 1.0, t)) * smoothstep(0.0, 0.1, front - t) * (1.0 - gone);
	vec3 color = glow_color.rgb * body * (layer < 0.5 ? 1.2 : 0.9) + core_color.rgb * body * body * (layer < 0.5 ? 1.5 : 0.25);
	ALBEDO = color;
	ALPHA = clamp(body * 1.5, 0.0, 1.0);
}
