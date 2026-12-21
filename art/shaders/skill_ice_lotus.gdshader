shader_type spatial;
// The bud and petals of Ice Lotus: faceted, translucent ice with a bright rim. Each flat face of the mesh gets its
// own tone (the face normal is taken from screen derivatives, so a plain low-poly mesh looks cut), the colour runs
// from deep blue to ice blue along `gradient_axis` over `gradient_m` metres of the mesh, and the edge of the
// silhouette is lit by a rim. The bud also carries a white core whose glow (`core_glow`) the effect lowers as the
// lotus runs out of time; petals leave it at 0. `fade` dims the whole mesh and game_time comes from the effect, so
// it holds on Pause; `flicker` 0 (Reduce flashing) keeps the shimmer still and lowers the core. A petal
// instance's custom data x is the flash of its layer just opened: a bright tip and a vein along it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 deep_color : source_color = vec4(0.08, 0.28, 0.62, 1.0);
uniform vec4 ice_color : source_color = vec4(0.5, 0.82, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Direction along which the colour gradient runs in mesh space, and its length in metres.
uniform vec3 gradient_axis = vec3(0.0, 1.0, 0.0);
uniform float gradient_m = 1.2;
// Opacity of the body and of its rim.
uniform float body_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.9;
uniform float rim_power = 2.2;
uniform float core_glow : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying float v_along;
varying float v_across;
varying float v_flash;

void vertex() {
	v_across = VERTEX.x;
	v_flash = INSTANCE_CUSTOM.x;
	v_along = clamp(dot(VERTEX, normalize(gradient_axis)) / max(gradient_m, 0.001), 0.0, 1.0);
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float to_eye = abs(dot(face, normalize(VIEW)));
	float facet = abs(dot(face, normalize(vec3(0.35, 0.8, 0.5))));
	float rim = pow(1.0 - to_eye, rim_power);
	float shimmer = 1.0 + 0.08 * sin(game_time * 5.0 + v_along * 6.0) * flicker;
	vec3 col = mix(deep_color.rgb, ice_color.rgb, v_along) * (0.6 + 0.5 * facet) * shimmer;
	col = mix(col, rim_color.rgb, rim * 0.8);
	float core = core_glow * pow(to_eye, 2.5) * (1.0 - 0.45 * v_along) * mix(0.55, 0.9, flicker);
	col = mix(col, core_color.rgb, clamp(core, 0.0, 1.0));
	float vein = (1.0 - smoothstep(0.04, 0.12, abs(v_across))) * step(0.05, v_along);
	float tip = smoothstep(0.65, 1.0, v_along);
	float lit = v_flash * max(vein, tip) * mix(0.5, 1.0, flicker);
	col = mix(col, core_color.rgb, clamp(lit + core * 0.0, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(mix(body_alpha, rim_alpha, rim) + core * 0.3 + lit, 0.0, 1.0) * fade;
}
