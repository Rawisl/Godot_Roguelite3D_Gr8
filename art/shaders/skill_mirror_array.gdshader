shader_type spatial;
// The mirrors of Mirror Array, drawn as one MultiMesh of upright quads (INSTANCE_CUSTOM.x is how far the mirror
// has risen, y the flash of a bounce on the glass, z how far it has broken, w a seed). A thin silver frame
// runs round the quad's edge; the glass inside is a gradient that fakes a reflection (deep violet at the foot,
// pink-violet at the top, with a soft sheen across it), nothing is captured from the scene. `fade` dims the
// whole mirror, `flicker` 0 (Reduce flashing) lowers the flash.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 frame_color : source_color = vec4(0.84, 0.86, 0.92, 1.0);
uniform vec4 glass_high_color : source_color = vec4(0.79, 0.55, 0.96, 1.0);
uniform vec4 glass_low_color : source_color = vec4(0.23, 0.16, 0.42, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Size of the quad in metres and the width of the frame.
uniform vec2 size_m = vec2(1.0, 1.6);
uniform float frame_m = 0.07;
uniform float glass_alpha : hint_range(0.0, 1.0) = 0.72;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float flicker = 1.0;

varying vec4 v_custom;
varying vec2 v_local;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_local = VERTEX.xy;
}

void fragment() {
	float rise = v_custom.x;
	float flash = v_custom.y;
	float broken = v_custom.z;
	float seed = v_custom.w;
	float up = clamp(v_local.y / size_m.y, 0.0, 1.0);
	float across = clamp(v_local.x / size_m.x + 0.5, 0.0, 1.0);
	if (up > rise) {
		discard;
	}
	float edge = min(min(v_local.x + size_m.x * 0.5, size_m.x * 0.5 - v_local.x), min(v_local.y, size_m.y - v_local.y));
	float on_frame = 1.0 - smoothstep(frame_m * 0.8, frame_m, edge);
	// The reflection: a vertical gradient plus a soft sheen band and a thin second one next to it.
	float d = (across + up * 0.7) - (0.55 + 0.12 * sin(seed * 6.2832));
	float sheen = exp(-d * d * 36.0) * 0.55 + exp(-(d - 0.3) * (d - 0.3) * 260.0) * 0.3;
	vec3 glass = mix(glass_low_color.rgb, glass_high_color.rgb, up) + core_color.rgb * sheen;
	vec3 col = mix(glass, frame_color.rgb, on_frame);
	// A bounce lights the glass; the lit part is the glass, not the frame.
	col += core_color.rgb * flash * (0.35 + 0.65 * (1.0 - on_frame)) * mix(0.5, 1.0, flicker);
	// A breaking mirror whitens and goes.
	col = mix(col, core_color.rgb, broken * mix(0.4, 0.8, flicker));
	float alpha = clamp(mix(glass_alpha, 1.0, on_frame) + flash * 0.25, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = alpha * (1.0 - broken) * fade;
}
