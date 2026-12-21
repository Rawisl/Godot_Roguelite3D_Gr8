shader_type spatial;
// The souls of Soul Lantern, one multimesh of quads. The instance's X axis is the way the soul moves (its
// length is how long the flame behind it is drawn) and the length of its Y axis is its width; the quad turns
// round that axis to face the camera, the head at the instance's origin. Custom data, x: how far through its
// drift it is (0 to 1), y: a seed, z: 1 once it drifts up after the lantern, w: how ready it is to go at an
// enemy (a tightening ring round it). The instance colour: r 1 while it dashes (white hot), a dims it. A soul
// is a round head with two dark eyes' worth of hot core and a flickering tail; added to what is behind.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 glow_color : source_color = vec4(0.36, 0.95, 0.78, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 dash_color : source_color = vec4(0.6, 0.8, 1.0, 1.0);
uniform float brightness = 1.0;
uniform float game_time = 0.0;
// 1 lets the souls shimmer, 0 keeps them still (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;
varying vec4 v_color;
// Metres from the head: x behind it, y across; and the tail's length and the soul's width.
varying vec2 v_at;
varying vec2 v_size;

void vertex() {
	vec3 head = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	float tail = length(axis);
	float width = length(MODEL_MATRIX[1].xyz);
	vec3 ahead = axis / max(tail, 0.0001);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - head;
	vec3 side = normalize(cross(ahead, to_cam) + vec3(0.0001, 0.0, 0.0));
	float along = mix(-width * 0.8, tail + width * 0.8, UV.x);
	float across = (UV.y - 0.5) * width * 1.6;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(head - ahead * along + side * across, 1.0);
	v_at = vec2(along, across);
	v_size = vec2(tail, width);
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;
}

void fragment() {
	float life = clamp(v_custom.x, 0.0, 1.0);
	float seed = v_custom.y;
	float drifting = v_custom.z;
	float ready = v_custom.w;
	float dash = v_color.r;
	float radius = v_size.y * 0.5;
	float back = clamp(v_at.x / max(v_size.x, 0.001), 0.0, 1.0);
	float wave = sin(v_at.x * 16.0 - game_time * 12.0 + seed * 9.0) * radius * 0.35 * back * flicker;
	float half_w = v_at.x < 0.0 ? sqrt(max(radius * radius - v_at.x * v_at.x, 0.0)) : radius * (1.0 - back * 0.85);
	float d = abs(v_at.y + wave) / max(half_w, 0.001);
	float body = (1.0 - smoothstep(0.4, 1.0, d)) * (1.0 - back) * step(v_at.x, v_size.x);
	float r = length(v_at) / radius;
	float core = exp(-r * r * 3.5);
	float halo = exp(-r * r * 0.9) * 0.45;
	// Ready to go: a ring drawing tight round it.
	float ring = exp(-pow((r - mix(1.6, 0.9, ready)) / 0.12, 2.0)) * ready;
	vec3 tint = mix(glow_color.rgb, dash_color.rgb, dash);
	float shimmer = 1.0 + 0.2 * sin(game_time * 9.0 + seed * TAU) * flicker;
	vec3 colour = tint * (body * 0.9 + halo + ring) + core_color.rgb * core * (0.8 + 0.5 * dash);
	float fade = mix(1.0, 1.0 - life * life, drifting);
	ALBEDO = clamp(colour * fade * shimmer * brightness * v_color.a, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
