shader_type spatial;
// Where a star of Star Shower lands: a flat square, one MultiMesh instance a landing. Instance custom data: x the
// share of its life gone, y 1 for the last star, z a seed. A short flash at the middle, a star of sharp rays with
// many points, and a thin wave running to the edge; the last star has more rays and a second, thicker ring of
// energy behind the first wave.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 light_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.42, 0.3, 0.95, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// 1 lets the middle flash, 0 keeps it low (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float life = clamp(v_custom.x, 0.0, 1.0);
	float last = v_custom.y;
	float seed = v_custom.z;
	float run = 1.0 - pow(1.0 - min(life / 0.6, 1.0), 3.0);
	float fade = 1.0 - smoothstep(0.45, 1.0, life);
	float points = mix(6.0, 10.0, last);
	float long_ray = pow(abs(cos(a * points * 0.5 + seed * TAU)), 40.0);
	float short_ray = pow(abs(sin(a * points * 0.5 + seed * TAU)), 70.0) * 0.6;
	float rays = long_ray * step(r, run * 0.95) * (1.0 - r) + short_ray * step(r, run * 0.6) * (1.0 - r / 0.65);
	float wave = exp(-pow((r - run * 0.94) / (0.02 + 0.02 * (1.0 - life)), 2.0));
	float flash = exp(-r * r * 18.0) * pow(1.0 - min(life / 0.3, 1.0), 2.0) * mix(0.35, 1.0, flicker);
	vec3 colour = light_color.rgb * (wave * 0.9 + max(rays, 0.0) * 1.8) + core_color.rgb * (flash * 1.8 + wave * 0.3 + long_ray * rays);
	if (last > 0.5) {
		float second = 1.0 - pow(1.0 - clamp((life - 0.12) / 0.7, 0.0, 1.0), 2.0);
		colour += deep_color.rgb * exp(-pow((r - second * 0.9) / 0.09, 2.0)) * 1.4 * step(0.12, life);
	}
	ALBEDO = clamp(colour * fade * (1.0 - step(1.0, r)), vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
