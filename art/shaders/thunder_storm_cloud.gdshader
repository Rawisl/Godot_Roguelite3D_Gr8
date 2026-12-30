shader_type spatial;
// The storm that gathers over the lightning greatsword's last blow (thunder_storm.gd): soft billows of dark cloud that wheel about
// an eye, all of them one draw call of quads that face the camera. On the side of +z, where the camera is, they thin out, so the
// dragon that comes out of the eye is seen. INSTANCE_CUSTOM says where a billow is: x its turn in radians, y metres from the
// middle, z metres above it, w how big; the instance's COLOR.r is a number of its own. They run in from outside as the storm
// gathers, and lightning lights one after another from within.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;

#include "res://art/shaders/thunder_sword.gdshaderinc"

// 0 nothing there, 1 all gathered.
uniform float gathered : hint_range(0.0, 1.0) = 1.0;
// 1 as lightning breaks out of the eye.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float outer = 6.4;
uniform float spin = 0.5;
// How much broader it lies across the view than deep.
uniform float broad = 1.5;
// Where round the eye they are gone, as the sine of the turn: from here on fewer, from there on none.
uniform vec2 open = vec2(0.05, 0.8);
uniform vec4 belly_color : source_color = vec4(0.075, 0.068, 0.115, 1.0);
uniform vec4 top_color : source_color = vec4(0.40, 0.385, 0.49, 1.0);
// Share of the billows that glow from within at any moment.
uniform float glow : hint_range(0.0, 1.0) = 0.1;
uniform float thickness : hint_range(0.0, 1.0) = 0.9;

varying flat float seed;
varying flat float inside;
varying flat float here;

void vertex() {
	seed = COLOR.r;
	inside = 1.0 - clamp(INSTANCE_CUSTOM.y / outer, 0.0, 1.0);
	here = smoothstep(0.0, 1.0, clamp(gathered * 1.7 - seed * 0.7, 0.0, 1.0));
	float turn = INSTANCE_CUSTOM.x + clock * spin * (0.6 + inside);
	float out_ = INSTANCE_CUSTOM.y * mix(1.8, 1.0, here);
	here *= 1.0 - smoothstep(open.x, open.y, sin(turn));
	vec4 middle = MODEL_MATRIX * vec4(cos(turn) * out_ * broad, INSTANCE_CUSTOM.z, sin(turn) * out_, 1.0);
	float wide = INSTANCE_CUSTOM.w * mix(0.55, 1.0, here) * step(0.004, here);
	vec3 world = middle.xyz + (INV_VIEW_MATRIX[0].xyz * VERTEX.x * 1.2 + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * wide * 2.0;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 own = vec2(seed * 7.3, seed * 3.9);
	float rough = texture(noise_tex, p * 0.21 + own + vec2(clock * 0.02, 0.0)).r;
	float fine = texture(noise_tex, p * 0.55 + own * 1.7 - vec2(clock * 0.035, 0.0)).b;
	float lump = rough * 0.65 + fine * 0.35;
	float d = length(p);
	float body = smoothstep(1.0, 0.42, d + (0.5 - lump) * 1.1) * (1.0 - smoothstep(0.82, 1.0, d));
	// Light from above on every billow, dark under it.
	float light = clamp(p.y * 0.5 + 0.42 + (lump - 0.5) * 1.3, 0.0, 1.0);
	vec3 rgb = mix(belly_color.rgb, top_color.rgb, smoothstep(0.25, 0.95, light));
	// Now one of them glows from within, now another.
	float beat = floor(clock * 9.0 + seed * 31.0);
	float lit = step(1.0 - glow, fract(sin(beat * 12.9898 + seed * 78.233) * 43758.5453)) * (0.3 + 0.7 * inside);
	lit = max(lit, flash * (0.3 + 0.7 * inside)) * (1.0 - smoothstep(0.1, 0.9, d));
	rgb = mix(rgb, bolt_color.rgb, lit * 0.8 * (0.4 + lump));
	ALBEDO = rgb;
	ALPHA = body * here * thickness;
}
