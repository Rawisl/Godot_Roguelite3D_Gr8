shader_type spatial;
// Trail of a claw, a tail or a blade (DemonSweep): an arc round the origin or a straight cut along +Z. Local metres.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script.
uniform float straight = 0.0;
uniform float radius = 3.0;
uniform float half_arc = 1.0;
uniform float side = 1.0;
uniform float band = 0.9;
uniform float length = 3.0;
uniform float lines = 1.0;
uniform float share = 0.0;
uniform float fade = 1.0;
// How much of the trail behind the edge stays, as a share of the whole.
uniform float tail : hint_range(0.1, 1.5) = 0.8;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	// done: 0 at the start of the stroke to 1 at its end. off: 0 on the outer edge to 1 on the inner.
	float done;
	float off;
	float within;
	if (straight > 0.5) {
		done = at.y / length;
		float across = (at.x / band + 0.5) * lines;
		off = abs(fract(across) - 0.5) * 2.0;
		within = step(0.0, across) * step(across, lines);
	} else {
		float r = sqrt(dot(at, at));
		done = 0.5 - side * atan(at.x, at.y) / (2.0 * half_arc);
		off = (radius - r) / band;
		within = step(0.0, off) * step(off, 1.0);
	}
	within *= step(0.0, done) * step(done, 1.0);
	float behind = share - done;
	float drawn = smoothstep(0.0, 0.02, behind) * (1.0 - smoothstep(tail * 0.3, tail, behind));
	// Thin at both ends of the stroke.
	float taper = smoothstep(0.0, 0.25, done) * (1.0 - smoothstep(0.85, 1.0, done) * 0.6) * mix(0.35, 1.0, fade);
	float body = 1.0 - smoothstep(taper * 0.75, max(taper, 0.01), off);
	float hot = 1.0 - smoothstep(0.0, max(taper * 0.35, 0.01), off);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, 1.0 - smoothstep(0.2, 0.8, off));
	ALBEDO = mix(color, core_color.rgb, hot * fade);
	ALPHA = body * drawn * within * fade;
}
