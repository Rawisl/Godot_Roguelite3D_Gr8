shader_type spatial;
// The violet blaze that bursts up round whoever holds the lightning sword as it turns into a greatsword and back (thunder_body.gd). One mesh of three quads, told apart by UV2.x: a sheet of
// flame that stands behind them and faces the camera, a low one before their feet, and a glow on the ground. UV.x is -1..1 across, UV.y 0..1
// up, or -1..1 for the glow. `power` is how strong it burns, `gone` tears it off upward.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 hot_color : source_color = vec4(0.90, 0.80, 1.0, 1.0);
uniform vec4 aura_color : source_color = vec4(0.63, 0.40, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.33, 0.11, 0.76, 1.0);
// Metres: half its width, its height, how far behind and before them the sheets stand, and the glow's radius.
uniform float half_width = 1.35;
uniform float height = 2.9;
uniform float apart = 0.42;
uniform float glow_size = 1.7;
// How fast the flames climb.
uniform float climb = 1.15;
uniform float brightness = 1.15;
// Set by the script. `lift` is how far above the ground they are.
uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float flare : hint_range(0.0, 1.0) = 0.0;
uniform float lift = 0.0;
uniform float swell = 1.0;
uniform float clock = 0.0;

varying flat float kind;

void vertex() {
	kind = UV2.x;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z) + vec3(0.0001, 0.0, 0.0));
	vec3 near = cross(right, vec3(0.0, 1.0, 0.0));
	vec3 at;
	if (kind > 1.5) {
		at = (right * UV.x + near * UV.y) * glow_size * swell * (1.0 + flare * 0.5 + gone);
		at.y = 0.07 - lift;
	} else {
		float front = step(0.5, kind);
		float tall = height * mix(1.0, 0.42, front) * (0.75 + 0.25 * power + flare * 0.35 + gone * 1.3) * swell;
		at = right * UV.x * half_width * mix(1.0, 0.92, front) * mix(1.0, swell, 0.8) * (1.0 - gone * 0.35) + vec3(0.0, UV.y * tall, 0.0);
		at += near * apart * mix(-1.0, 1.0, front);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + at, 1.0)).xyz;
}

void fragment() {
	vec4 acc;
	if (kind > 1.5) {
		float r = length(UV);
		float swirl = texture(noise_tex, UV * 0.42 + vec2(clock * 0.09, -clock * 0.13)).r;
		float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.6) * (0.45 + 0.8 * swirl);
		a *= power * (1.0 - gone) * (0.75 + flare);
		acc = vec4(mix(edge_color.rgb, aura_color.rgb, a) * a, a * 0.45);
	} else {
		float front = step(0.5, kind);
		float up = UV.y;
		float broad = texture(noise_tex, vec2(UV.x * 0.33 + front * 0.37, up * 0.30 - clock * climb * 0.42)).r;
		float fine = texture(noise_tex, vec2(UV.x * 0.8 + front * 0.61, up * 0.62 - clock * climb)).b;
		// An egg that runs out into a point, its bottom round.
		float wide = 0.64 * sqrt(clamp(up * 5.0 + 0.12, 0.0, 1.0)) * pow(max(1.0 - up, 0.0), 0.85);
		float inside = (wide - abs(UV.x)) + ((broad - 0.5) * 1.0 + (fine - 0.5) * 0.45) * (0.16 + 0.62 * up);
		// It thins to nothing as it burns low, and is torn apart from below as it goes.
		inside -= (1.0 - power) * 0.24 + gone * (1.25 - up * 0.75) * (0.55 + fine * 0.9);
		float hem = (1.0 - smoothstep(0.6, 1.0, up)) * (1.0 - smoothstep(0.78, 1.0, abs(UV.x))) * smoothstep(0.0, 0.06, up);
		// Dark violet outside, brighter tongues inside that run upward, thin where the body stands.
		float body = smoothstep(-0.10, 0.22, inside);
		float tongue = smoothstep(0.35, 0.75, fine * 0.6 + broad * 0.5) * smoothstep(0.02, 0.2, inside);
		float rim = smoothstep(-0.02, 0.05, inside) * (1.0 - smoothstep(0.05, 0.17, inside));
		float a = body * hem * mix(0.55, 0.22, front);
		acc = vec4(edge_color.rgb * a * 1.25, a * 0.8);
		acc += vec4(aura_color.rgb * 0.65, 0.12) * (tongue * 0.7 + rim * 0.8) * hem * mix(1.0, 0.45, front);
		acc = mix(acc, vec4(mix(aura_color.rgb, hot_color.rgb, tongue) * 1.2, 0.75) * smoothstep(0.0, 0.25, inside) * hem, flare * mix(0.7, 0.35, front));
		acc *= smoothstep(0.0, 0.25, power);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
