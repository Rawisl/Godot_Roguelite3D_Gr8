shader_type canvas_item;
// Circle of the Hazard exit cinematic, lying on the ground around the commander's feet like the
// ring of the way in. Each pixel's camera ray is cut with the ground plane through the feet and
// measured from them, so the circle follows the floor in perspective, not the screen.
// With `inside` off the cover is outside the circle and the circle opens on what is behind (the
// way back to the arena); with `inside` on the cover is inside it (the black that spreads from a
// fallen commander). The cover is `frame` when use_frame is on, else fill_color. The edge wobbles
// like the ring of the way in, with a glowing rim.

uniform sampler2D frame : filter_linear, repeat_disable;
uniform bool use_frame = false;
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform bool inside = false;
// Camera rays across the screen, relative to the commander's feet (set from the camera each frame).
uniform vec3 ray_origin;
uniform vec3 origin_right;
uniform vec3 origin_down;
uniform vec3 ray_direction;
uniform vec3 direction_right;
uniform vec3 direction_down;
// Radius on the ground, in metres.
uniform float radius = 0.0;
uniform vec4 rim_color : source_color = vec4(0.8, 0.65, 1.0, 1.0);
// Rim and wobble, in metres.
uniform float rim_width = 0.35;
uniform float wobble = 0.45;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 origin = ray_origin + UV.x * origin_right + UV.y * origin_down;
	vec3 direction = ray_direction + UV.x * direction_right + UV.y * direction_down;
	float to_plane = -origin.y / min(-0.0001, direction.y);
	vec2 ground = origin.xz + direction.xz * to_plane;
	// A ray that never reaches the ground counts as infinitely far.
	float hits = step(direction.y, -0.0001) * step(0.0, to_plane);
	float angle = atan(ground.y, ground.x);
	float waves = sin(angle * 23.0 + radius * 1.4) * sin(angle * 11.0 - radius * 0.9);
	float edge = mix(1e6, length(ground), hits) - radius - waves * wobble * smoothstep(1.0, 10.0, radius);
	float feather = max(fwidth(edge), 0.05);
	float covered = inside ? 1.0 - smoothstep(-feather, feather, edge) : smoothstep(-feather, feather, edge);
	vec4 cover = use_frame ? vec4(texture(frame, SCREEN_UV).rgb, 1.0) : fill_color;
	float rim = exp(-pow(edge / max(rim_width, 0.0001), 2.0)) * step(0.01, radius);
	vec3 col = mix(cover.rgb, rim_color.rgb, rim * rim_color.a);
	COLOR = vec4(col, max(covered * cover.a, rim * rim_color.a) * fade);
}
