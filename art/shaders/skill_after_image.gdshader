shader_type spatial;
// `scan` runs a thin light from the feet to the head once, and `flash` lights every crack together just before
// the copy breaks.
// The frozen copy of the commander an After Image leaves: a see-through jade-blue body with a bright edge where it is
// seen edge-on, over which glowing cracks spread out from `centre` (the middle of the body, in world space) as `spread`
// runs from 0 to 1. The cracks are the edges of a 3D cell pattern, so they run across the whole shape and not along
// its texture. `fade` dims the whole copy and `flicker` 0 (Reduce flashing) lowers the core and the edge. It is a
// different look from the solid Mirror Fox decoy: glassy, blue and cracked.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 jade_color : source_color = vec4(0.2, 0.82, 0.78, 1.0);
uniform vec4 indigo_color : source_color = vec4(0.1, 0.12, 0.45, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.3;
// Higher power is a thinner edge.
uniform float rim_power = 2.2;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.95;
// Cells a metre across the pattern, the width of a crack in cell units, and how far from centre the cracks have
// reached when spread is 1 (metres).
uniform float crack_scale = 4.0;
uniform float crack_width = 0.12;
uniform float crack_reach = 1.8;
uniform float crack_gain = 1.4;
uniform float scan : hint_range(0.0, 1.5) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 centre = vec3(0.0);
uniform float spread : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float flicker = 1.0;

varying vec3 v_world;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Distance gap between the nearest and the second nearest cell point: near zero along the cell edges.
float cell_edge(vec3 p) {
	vec3 cell = floor(p);
	vec3 local = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 step_to = vec3(float(x), float(y), float(z));
				float d = length(step_to + hash3(cell + step_to) - local);
				if (d < nearest) {
					second = nearest;
					nearest = d;
				} else if (d < second) {
					second = d;
				}
			}
		}
	}
	return second - nearest;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power) * rim_alpha * mix(0.6, 1.0, flicker);
	float up = clamp((v_world.y - centre.y) / 1.6 + 0.5, 0.0, 1.0);
	vec3 body = mix(indigo_color.rgb, jade_color.rgb, up) * fill_alpha;
	vec4 acc = vec4(body, fill_alpha);
	acc += vec4(mix(jade_color.rgb, core_color.rgb, 0.5) * rim, rim);
	// The light sweeping up the body.
	float height = (v_world.y - centre.y) / 1.8 + 0.5;
	float band = exp(-pow((height - scan) / 0.06, 2.0)) * mix(0.5, 1.0, flicker);
	acc += vec4(mix(jade_color.rgb, core_color.rgb, 0.6) * band * 0.8, band * 0.5);
	if (spread > 0.0) {
		float reach = spread * crack_reach;
		float gate = 1.0 - smoothstep(reach - 0.3, reach, distance(v_world, centre));
		float line = (1.0 - smoothstep(crack_width * 0.35, crack_width, cell_edge(v_world * crack_scale))) * gate;
		// Finer branches come in during the second half.
		float fine = (1.0 - smoothstep(crack_width * 0.25, crack_width * 0.7, cell_edge(v_world * crack_scale * 2.3))) * gate
				* smoothstep(0.45, 0.9, spread);
		float halo = (1.0 - smoothstep(crack_width, crack_width * 3.0, cell_edge(v_world * crack_scale))) * gate;
		line = max(line, fine * 0.7);
		float blink = 1.0 + 0.15 * sin(spread * 16.0 + v_world.y * 9.0) * flicker;
		vec3 glow = mix(jade_color.rgb, core_color.rgb, 0.85 * mix(0.5, 1.0, flicker));
		acc += vec4(glow * line * crack_gain * blink * (1.0 + flash), line);
		acc += vec4(jade_color.rgb * halo * (0.25 + 0.75 * flash), halo * 0.2);
		acc += vec4(core_color.rgb * flash * 0.35 * mix(0.3, 1.0, flicker), flash * 0.2);
	}
	acc *= fade;
	ALBEDO = acc.rgb;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
