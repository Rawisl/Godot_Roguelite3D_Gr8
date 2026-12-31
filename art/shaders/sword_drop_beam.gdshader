shader_type spatial;
// The light a sword comes down in: one tall flat strip that always turns its face to the camera round the upright axis,
// with a white-hot core, a wide halo in the sword's colour and threads of light that run down it. It is laid over the
// field (premultiplied), so it reads on bright grass as well as in the dark. UV.y runs from the sky (0) to the ground (1).
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

// Palette `sword_drop_beam`.
uniform vec4 beam_color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float strength = 1.0;
// 0 to 1: how far down from the sky the light has come.
uniform float reach = 1.0;
// Share of its full width the strip has now.
uniform float width = 1.0;
// Half widths of the core and the halo, against half the strip.
uniform float core_width = 0.1;
uniform float halo_width = 0.62;
// Where on the strip the sword falls now (UV.y); above 1 none does. The light trails behind it up to the sky.
uniform float sword_at = 2.0;
// Times the threads run past in a second; 0 holds them still (Reduced motion).
uniform float thread_speed = 0.5;
// Metres it stands behind its middle, seen from the camera, so what comes down in it stays in front.
uniform float set_back = 0.45;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 toward = INV_VIEW_MATRIX[2].xyz;
	toward.y = 0.0;
	toward = normalize(toward + vec3(0.0, 0.0, 0.0001));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), toward));
	vec3 at = middle + side * VERTEX.x * width + vec3(0.0, VERTEX.y, 0.0) - toward * set_back;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

float hash(float n) {
	return fract(sin(n * 91.7) * 43758.5453);
}

void fragment() {
	float off = abs(UV.x - 0.5) * 2.0;
	// The light meets the ground in a round pool, so its end bends up towards the sides.
	float up = 1.0 - UV.y - (1.0 - sqrt(max(1.0 - off * off, 0.0))) * 0.03;
	// The foot flares out where the light meets the ground.
	float foot = exp(-up * 26.0);
	float core = exp(-pow(off / (core_width * (1.0 + foot * 1.2)), 2.0));
	float halo = exp(-pow(off / (halo_width * (1.0 + foot * 0.25)), 2.0) * 1.6) * smoothstep(1.0, 0.75, off);
	float cell = floor(UV.x * 22.0);
	float run = fract(UV.y * (2.0 + 2.0 * hash(cell)) - TIME * thread_speed * (0.7 + hash(cell + 7.0)) + hash(cell + 3.0));
	float thread = smoothstep(0.5, 0.1, abs(fract(UV.x * 22.0) - 0.5)) * smoothstep(0.0, 0.7, run) * smoothstep(1.0, 0.85, run) * halo;
	float behind = sword_at - UV.y;
	float tail = step(0.0, behind) * exp(-behind * 9.0) * exp(-pow(off / 0.2, 2.0)) * step(sword_at, 1.0);
	float shown = smoothstep(reach + 0.02, reach - 0.06, UV.y) * strength;
	// The very end of the strip stays soft on the ground.
	shown *= smoothstep(0.0, 0.015, up);
	float body = clamp(halo * 0.5 + core * 0.6 + thread * 0.35 + tail * 0.8, 0.0, 1.0);
	vec3 light = beam_color.rgb * (halo * 0.62 + thread * 0.5 + foot * halo * 0.5) + core_color.rgb * (core * 0.8 + tail);
	ALBEDO = light * shown;
	ALPHA = clamp(body * 0.8 * shown, 0.0, 1.0);
}
