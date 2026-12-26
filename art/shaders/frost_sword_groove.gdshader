shader_type spatial;
// The furrow the ice greatsword's tip scratches into the ground (frost_drag.gd), a band along its way. UV: x metres
// along it, y -1..1 across; UV2.x: the clock when the tip came by. Dark, torn earth in the middle, a white-hot line of
// frost while it is fresh, ragged ice along both edges that melts back until only the scratch is left, then nothing.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/frost_sword.gdshaderinc"

uniform vec4 earth_color : source_color = vec4(0.055, 0.075, 0.13, 1.0);
uniform float life = 1.5;

varying vec2 on;
varying float born;

void vertex() {
	on = UV;
	born = UV2.x;
}

void fragment() {
	float t = clamp((clock - born) / life, 0.0, 1.0);
	float lump = texture(noise_tex, vec2(on.x * 0.55, on.y * 0.16)).r;
	float grain = texture(noise_tex, vec2(on.x * 1.7, on.y * 0.5 + 0.37)).b;
	float across = abs(on.y + (lump - 0.5) * 0.35);
	float gone = smoothstep(0.62, 1.0, t);
	// The scratch.
	float scratch = (1.0 - smoothstep(0.10, 0.34 + grain * 0.14, across)) * (1.0 - gone) * 0.62;
	vec4 acc = vec4(earth_color.rgb * scratch, scratch);
	// Ice that stands along the edges, in teeth.
	float reach = mix(0.95, 0.30, smoothstep(0.05, 0.75, t)) - grain * 0.42;
	float ice = smoothstep(0.16, 0.26, across) * (1.0 - smoothstep(reach - 0.05, reach, across)) * (1.0 - smoothstep(0.55, 0.85, t));
	vec3 rgb = ice_ramp(clamp(grain * 0.75 + (1.0 - across) * 0.35 + (1.0 - t) * 0.2, 0.0, 1.0));
	acc = mix(acc, vec4(rgb, 0.92), ice);
	// Where the tip has only just passed.
	float fresh = exp(-t * 11.0);
	float line = exp(-across * across * 26.0) * fresh;
	acc += vec4(mix(pale_color.rgb, white_color.rgb * white_gain, line) * line, line * 0.5);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
