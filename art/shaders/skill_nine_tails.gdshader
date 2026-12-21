shader_type spatial;
// The nine tails of Nine Tails: one curved ribbon mesh drawn once per tail from a multimesh, bent, swayed and
// stretched here so no bones or clips are needed. The ribbon mesh runs along u (UV.x, 0 at the root to 1 at the
// tip) and across (UV.y). The instance transform puts the root at its origin, the tail's direction along its
// -Z axis and the tail's full length in metres in the length of its Z axis. Each instance sets, in its custom
// data, x: reach, from about -1 (drawn back) through 0 (hanging at rest_length) to 1 (stretched to the full
// length); y: bend, -1..1 sideways (the tip swings out as it grows); z: dissolve, 0 solid to 1 gone, eating the
// tail from the root; w: a seed in 0..1 that offsets the sway, plus 1 for a tail twice as wide. Alpha is
// lower near the root so the fan stays see-through next to the fox. Flame runs from root to tip all the time;
// the instance colour carries: r how far the fire has run up the tail as it wakes, g how much fire is gathered
// at its tip for the next fireball, b the flick of a fireball just let go. game_time comes from the effect, so
// it holds on Pause.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 root_color : source_color = vec4(1.0, 0.55, 0.16, 1.0);
uniform vec4 tip_color : source_color = vec4(0.66, 0.84, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Metres a tail hangs at rest, before it stretches.
uniform float rest_length = 2.4;
// Widest half width of one tail in metres (the effect sets it from the strip width).
uniform float half_width = 0.75;
// Metres the tip swings out sideways at full bend.
uniform float bend_reach = 1.4;
// Metres a resting tail arches up in the middle, and how far its sway moves the tip.
uniform float arch_height = 0.4;
uniform float sway_amount = 0.45;
uniform float sway_speed = 2.2;
// Share of the alpha kept at the root of a resting tail.
uniform float root_fade : hint_range(0.0, 1.0) = 0.15;
// Brightness of a tail at rest, against 1 while it stabs.
uniform float idle_light : hint_range(0.0, 1.0) = 0.7;
uniform float game_time = 0.0;
// 1 lets the core pulse, 0 keeps it still and dimmer (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_data;
varying float v_seed;
varying vec3 v_fire;

vec3 tail_centre(float t, float ext, float bend, float phase, float reach) {
	float calm = 1.0 - clamp(reach, 0.0, 1.0);
	// Each tail waves at its own pace, and a second smaller wave runs out along it.
	float pace = sway_speed * (0.75 + 0.5 * fract(phase * 0.37));
	float wave = sin(game_time * pace * 2.1 - t * 6.0 + phase * 1.7) * 0.16 * t;
	float x = (bend * bend_reach + sin(game_time * pace + phase) * sway_amount * calm) * t * t + wave;
	float y = arch_height * sin(PI * t) * calm + cos(game_time * pace * 0.8 + phase) * sway_amount * 0.45 * t * t;
	return vec3(x, y, -ext * t);
}

void vertex() {
	float reach = INSTANCE_CUSTOM.x;
	float bend = INSTANCE_CUSTOM.y;
	float big = floor(INSTANCE_CUSTOM.w);
	float seed = INSTANCE_CUSTOM.w - big;
	float full = max(length(MODEL_MATRIX[2].xyz), 0.001);
	float rest = rest_length / full;
	float ext = reach >= 0.0 ? mix(rest, 1.0, reach) : rest * (1.0 + reach * 0.6);
	float t = UV.x;
	float side = UV.y * 2.0 - 1.0;
	float phase = seed * TAU;
	vec3 centre = tail_centre(t, ext, bend, phase, reach);
	vec3 ahead = tail_centre(min(t + 0.02, 1.0), ext, bend, phase, reach);
	vec3 behind = tail_centre(max(t - 0.02, 0.0), ext, bend, phase, reach);
	vec3 world_centre = (MODEL_MATRIX * vec4(centre, 1.0)).xyz;
	vec3 tangent = (MODEL_MATRIX * vec4(ahead - behind, 0.0)).xyz;
	vec3 to_camera = INV_VIEW_MATRIX[3].xyz - world_centre;
	vec3 across = cross(tangent, to_camera);
	across = length(across) > 0.0001 ? normalize(across) : MODEL_MATRIX[0].xyz;
	// A wide belly a little before the middle, a pointed tip, and a small stub at the root.
	float belly = pow(sin(PI * pow(t, 0.75)), 0.85);
	float profile = max(belly, 0.2 * (1.0 - t));
	float width = half_width * (1.0 + big) * profile * mix(1.0, 0.85, clamp(reach, 0.0, 1.0));
	vec3 world_point = world_centre + across * side * width;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_point, 1.0);
	v_data = vec4(t, side, reach, INSTANCE_CUSTOM.z);
	v_fire = COLOR.rgb;
	v_seed = seed;
}

void fragment() {
	float t = v_data.x;
	float across = abs(v_data.y);
	float reach = clamp(v_data.z, 0.0, 1.0);
	float dissolve = v_data.w;
	// Wisps along the edge make it soft and furry rather than a clean line.
	float wisp = 0.5 + 0.5 * sin(t * 34.0 + v_seed * TAU) * sin(t * 13.0 - v_seed * 5.0);
	float edge = across + wisp * 0.18 * smoothstep(0.1, 0.7, t);
	float body = 1.0 - smoothstep(0.5, 1.0, edge);
	float keep = smoothstep(dissolve * 1.25 - 0.25, dissolve * 1.25, t);
	float root = mix(mix(root_fade, 1.0, smoothstep(0.0, 0.5, t)), 1.0, reach * 0.7);
	vec3 colour = mix(root_color.rgb, tip_color.rgb, smoothstep(0.1, 0.95, t));
	float spine = (1.0 - smoothstep(0.0, 0.5, across)) * (1.0 - 0.4 * smoothstep(0.5, 1.0, t));
	float pulse = 1.0 + 0.15 * sin(game_time * 22.0 + v_seed * TAU) * flicker;
	float core = spine * mix(0.3, 1.0, reach) * mix(0.7, 1.0, flicker) * pulse;
	colour = mix(colour, core_color.rgb, clamp(core, 0.0, 1.0));
	// Tongues of flame climbing from the root to the tip.
	float climb = t * 9.0 - game_time * 5.0 + v_seed * 11.0;
	float flame = pow(0.5 + 0.5 * sin(climb + sin(t * 21.0 - game_time * 7.0 + v_data.y * 3.0) * 1.6), 3.0);
	colour = mix(colour, core_color.rgb, flame * spine * 0.55 * mix(0.5, 1.0, flicker));
	// The fire waking: nothing is lit past how far it has run, with a bright front.
	float run = v_fire.r * 1.15;
	float woken = 1.0 - smoothstep(run - 0.1, run, t);
	float front = exp(-pow((t - run + 0.06) / 0.07, 2.0)) * step(v_fire.r, 0.999);
	// Fire gathering at the tip, and the flick that lets it go.
	float tip = smoothstep(0.55, 1.0, t);
	colour = mix(colour, core_color.rgb, clamp(tip * v_fire.g * 0.85 + front + tip * v_fire.b, 0.0, 1.0));
	float light = mix(idle_light, 1.0, clamp(reach + v_fire.g * tip + v_fire.b, 0.0, 1.0));
	ALBEDO = colour * light * mix(0.35, 1.0, woken);
	ALPHA = clamp(body * keep * root * (1.0 + flame * 0.25 + tip * v_fire.g * 0.4), 0.0, 1.0);
}
