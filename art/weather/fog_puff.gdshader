shader_type spatial;
// Soft fog puff for the near fog particles. Puffs thin out inside the clear circle around the
// commander, so enemies near the commander stay easy to see, but keep a light layer there so the
// fog still reads close to the camera.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.79, 0.81, 0.82, 0.35);
// Centre of the clear circle on the ground, its radius and the width of its soft edge.
uniform vec3 clear_centre = vec3(0.0);
uniform float clear_radius = 0.0;
uniform float clear_edge = 4.0;
// Share of the fog kept inside the clear circle.
uniform float clear_keep : hint_range(0.0, 1.0) = 0.25;
// True turns each puff to face the camera; false keeps the mesh as it is (flat ground mist).
uniform bool billboard = true;
// Metres over which a puff thins out towards the ground; 0 turns this off.
uniform float ground_fade = 1.6;
// Puffs closer to the camera than this thin out, so none blocks the view.
uniform float camera_fade = 4.0;
// Metres over which a puff thins out where it passes through the ground or a character, so it
// never shows a hard line there.
uniform float soft_depth = 1.2;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying vec3 world_pos;

void vertex() {
	if (billboard) {
		// Face the camera, keeping the particle's own scale.
		mat4 face = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		face = face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
				vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
				vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * face;
		world_pos = (face * vec4(VERTEX, 1.0)).xyz;
	} else {
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	float round_edge = 1.0 - smoothstep(0.15, 0.5, length(UV - vec2(0.5)));
	float away = distance(world_pos.xz, clear_centre.xz);
	float outside = clear_radius > 0.0 ? smoothstep(clear_radius, clear_radius + clear_edge, away) : 1.0;
	float circle = mix(clear_keep, 1.0, outside);
	// Thin out towards the ground, so the quads never show where they cut into it.
	float above_ground = ground_fade > 0.0 ? smoothstep(0.0, ground_fade, world_pos.y) : 1.0;
	float near_camera = smoothstep(camera_fade * 0.35, camera_fade, distance(world_pos, CAMERA_POSITION_WORLD));
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, scene_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, scene_depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float behind = -view.z / view.w - (-VERTEX.z);
	float soft = clamp(behind / soft_depth, 0.0, 1.0);
	ALBEDO = color.rgb;
	ALPHA = color.a * COLOR.a * round_edge * round_edge * circle * above_ground * near_camera * soft;
}
