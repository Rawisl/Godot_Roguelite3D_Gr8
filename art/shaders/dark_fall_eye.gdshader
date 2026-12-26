shader_type spatial;
// The eye over the dark point as it falls (DarkFall): the one of the first page of the map's comic. A red almond that
// goes out into the dark at its edge, an iris of golden threads and a pupil like a cut stone. On a quad twice as wide as high, facing the camera.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 red : source_color = vec4(0.85, 0.0, 0.0, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.78, 0.2, 1.0);
// 0 shut, 1 as in the comic, more in rage.
uniform float open = 0.0;
// Width of the pupil against the comic's.
uniform float pupil = 1.0;
// Where it looks, in halves of its height.
uniform vec2 look = vec2(0.0);
uniform float light = 1.0;

float hash(float n) {
	return fract(sin(n * 91.17) * 4375.85);
}

// Threads of uneven length round the iris.
float threads(float around, float count) {
	float at = around * count;
	float which = floor(at);
	return (1.0 - smoothstep(0.0, 0.5, abs(fract(at) - 0.5))) * mix(0.35, 1.0, hash(mod(which, count) + count));
}

void vertex() {
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * wide, INV_VIEW_MATRIX[1] * high, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = (UV - 0.5) * vec2(4.0, -2.0);
	// The lids: a bowed line above and one below, not quite alike, that breathe a little.
	float x = clamp(at.x / 1.45, -1.0, 1.0);
	float bow = pow(cos(x * 1.5707963), 0.8);
	float upper = bow * (0.62 + 0.05 * sin(at.x * 3.1 + 0.8 + TIME * 0.7)) * open;
	float lower = -bow * (0.58 + 0.05 * sin(at.x * 2.7 + 2.0 - TIME * 0.6)) * open;
	float inside = min(upper - at.y, at.y - lower);
	vec2 seen = at - look;
	float r = length(seen);
	float around = atan(seen.y, seen.x) / TAU + 0.5;
	vec3 color = red.rgb * mix(0.9, 0.18, smoothstep(0.45, 1.4, abs(at.x)));
	float iris = 1.0 - smoothstep(0.535, 0.55, r);
	float reach = r / 0.55;
	float thread = max(threads(around + sin(r * 9.0) * 0.002, 64.0), threads(around, 41.0) * 0.8);
	float burn = clamp(1.25 - reach * 1.05, 0.0, 1.0);
	color = mix(color, mix(red.rgb * 0.75, gold.rgb, clamp(thread * burn * 1.7 + burn * burn * 0.5, 0.0, 1.0)), iris);
	color = mix(color, vec3(1.0, 0.93, 0.7), 1.0 - smoothstep(0.045, 0.052, length(seen - vec2(-0.16, 0.16))));
	float cut = abs(seen.x) / (0.155 * pupil) + abs(seen.y) / 0.47;
	color *= smoothstep(0.98, 1.02, cut);
	// No edge: it dims toward the lids and the corners until it is the dark.
	float shown = smoothstep(0.0, 0.62, inside / max(0.6 * bow * open, 0.001)) * (1.0 - smoothstep(0.6, 1.42, abs(at.x))) * step(0.004, open);
	ALBEDO = color * light * mix(0.5, 1.0, shown);
	ALPHA = shown * min(light, 1.0);
}
