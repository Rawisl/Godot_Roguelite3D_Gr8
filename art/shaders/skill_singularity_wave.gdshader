shader_type spatial;
// Layered shockwave rings of the Arcane Singularity's collapse, one multimesh of flat planes two metres
// wide (scaled to each ring's full size by SingularityFx). Each instance's custom data holds x: how far
// its front has gone (0 to 1 of the plane's half width), y: how thick the front is. A sharp white front
// with a violet trail behind it that thins and fades as it goes. Adds light.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 front_color : source_color = vec4(1.0, 0.93, 1.0, 1.0);
uniform vec4 trail_color : source_color = vec4(0.62, 0.18, 1.0, 1.0);
uniform float brightness = 1.1;
uniform float fade = 1.0;

varying vec2 local_xz;
varying float prog;
varying float thick;

void vertex() {
	local_xz = VERTEX.xz;
	prog = INSTANCE_CUSTOM.x;
	thick = max(INSTANCE_CUSTOM.y, 0.005);
}

void fragment() {
	float r = length(local_xz);
	float d = r - prog;
	float behind = exp(min(d, 0.0) / (thick * 2.5));
	float ahead = exp(-max(d, 0.0) / (thick * 0.25));
	float lit = behind * ahead;
	float hot = exp(-abs(d) / (thick * 0.5));
	float life = pow(max(1.0 - prog, 0.0001), 1.2);
	float rim = 1.0 - smoothstep(0.9, 1.0, r);
	vec3 col = mix(trail_color.rgb, front_color.rgb, hot);
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * lit * life * rim * brightness * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
