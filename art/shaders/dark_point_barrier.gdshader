shader_type spatial;
// The magic barrier round the middle of the dark point map: a dome of light on a mesh of loose panes (ShardMeshes.dome).
// Bright along its rim and on the ground, all but clear where one looks through it. Where it is struck, rings of light
// run out over it. As its HP falls cracks run over it, some panes fall out and it pales (BarrierDome).
// While it keeps the commander out it is red (RingGate): the red runs round it both ways from where the commander went
// out, a tall hot crest at each front, and the blue comes back the same way.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/dark_point_shards.gdshaderinc"

uniform vec4 wall_color : source_color = vec4(0.35, 0.62, 1.0, 0.5);
uniform vec4 line_color : source_color = vec4(0.75, 0.9, 1.0, 0.95);
uniform float streaks = 48.0;
uniform float climb_speed = 0.15;
// How narrow the light along the rim is, how much of it there is where one looks straight through, and in the rings
// that turn round the dome.
uniform float rim_power = 2.6;
uniform float clear_light = 0.045;
uniform float band_light = 0.4;
uniform float band_speed = 0.12;

group_uniforms struck;
uniform vec4 hit_color : source_color = vec4(0.72, 0.92, 1.0, 1.0);
// Metres a second a ring runs, and how wide it is.
uniform float ring_speed = 7.0;
uniform float ring_width = 0.34;
// Times the light of a blow, and of the cracks; both burn white in the middle.
uniform float hit_light = 1.8;

group_uniforms worn;
uniform vec4 crack_color : source_color = vec4(0.4, 0.8, 1.0, 1.0);
uniform float crack_light = 1.7;
uniform vec4 last_crack_color : source_color = vec4(1.0, 0.42, 0.14, 1.0);
// Share of its light left with the last of its HP, and how deep it fails in fits then.
uniform float worn_light = 0.5;
uniform float worn_flicker = 0.4;

group_uniforms shut;
uniform vec4 shut_wall_color : source_color = vec4(1.0, 0.1, 0.06, 0.8);
uniform vec4 shut_line_color : source_color = vec4(1.0, 0.24, 0.12, 1.0);
// Share of the height the bright line on the ground takes while shut, 0.025 otherwise.
uniform float shut_line_height = 0.06;
// The crest of the red as it spreads, and of the blue as it comes back.
uniform vec4 shut_crest_color : source_color = vec4(1.0, 0.72, 0.4, 1.0);
uniform vec4 open_crest_color : source_color = vec4(0.8, 0.95, 1.0, 1.0);
// Share of the half ring a crest covers, and how far its edge flickers.
uniform float crest_width = 0.09;
uniform float crest_flicker = 0.025;
// How much of its light the red loses and gains as it breathes, and breaths a second.
uniform float shut_pulse = 0.25;
uniform float shut_pulse_speed = 1.2;

group_uniforms;
// Set by RingGate. Where the change starts, as a direction on the ground, and how far round the ring
// the red and then the blue have come: 0 not begun, 1 the whole ring.
uniform vec2 change_from = vec2(1.0, 0.0);
uniform float shut_spread : hint_range(0.0, 1.0) = 0.0;
uniform float open_spread : hint_range(0.0, 1.0) = 0.0;
// Set by BarrierDome. Blows: the place and the strength (above 1 it runs over the whole dome), and the seconds since.
uniform vec4 hits[6];
uniform float hit_age[6];
uniform int hit_count = 0;
// 0 whole to 1 all but broken, and the light that goes through every pane as it gives way or holds against a great blow.
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float jolt = 0.0;

varying vec3 spot;
varying vec3 out_way;
varying float gone;
varying float loosened;

void vertex() {
	spot = VERTEX;
	out_way = (MODELVIEW_MATRIX * vec4(normalize(VERTEX), 0.0)).xyz;
	vec3 middle = CUSTOM0.xyz;
	float chance = CUSTOM0.w;
	gone = loose_for(middle, chance);
	loosened = shaky(middle, chance);
	if (gone >= GONE_AFTER) {
		VERTEX = middle;
	} else if (gone > 0.0) {
		vec3 axis = normalize(vec3(chance - 0.5, 0.6, fract(chance * 7.3) - 0.5));
		vec3 speed = normalize(middle) * mix(0.6, 2.4, fract(chance * 13.7));
		VERTEX = middle + turned(axis, gone * mix(1.5, 6.0, chance)) * (VERTEX - middle) * mix(1.0, 0.7, gone / GONE_AFTER)
				+ speed * gone + vec3(0.0, -5.0 * gone * gone, 0.0);
		VERTEX.y = max(VERTEX.y, 0.04);
	}
}

// 1 where a front has passed, x; its crest, y.
vec2 front(float along, float spread) {
	// From just before the start to past the far side, so that both ends are clean.
	float at = mix(-crest_width, 1.0 + crest_width, spread);
	float behind = at - along;
	float crest = smoothstep(-0.25 * crest_width, 0.0, behind) * smoothstep(crest_width, 0.0, behind);
	return vec2(smoothstep(-0.02, 0.02, behind), crest);
}

// A thin ring round the dome at a height, broken into dashes that turn.
float band(float up, float at, float around, float dashes, float speed) {
	float line = smoothstep(0.014, 0.0, abs(up - at));
	return line * smoothstep(-0.25, 0.1, sin(around * dashes + TIME * speed * TAU));
}

void fragment() {
	vec3 way = normalize(spot);
	float up = way.y;
	float around = atan(spot.z, spot.x);
	float rim = pow(1.0 - abs(dot(normalize(out_way), VIEW)), rim_power);
	float streak = 0.5 + 0.5 * sin(around * streaks + sin((up * 2.2 - TIME * climb_speed) * TAU) * 1.5);

	// 0 where the change starts, 1 on the far side of the ring.
	float along = acos(clamp(dot(normalize(spot.xz + vec2(0.0001)), change_from), -1.0, 1.0)) / PI;
	along += crest_flicker * (sin(up * 24.0 - TIME * 17.0) * 0.6 + sin(up * 50.0 + TIME * 29.0) * 0.4);
	vec2 shut = front(along, shut_spread);
	vec2 open = front(along, open_spread);
	float red = shut.x * (1.0 - open.x);
	float pulse = 1.0 - shut_pulse * red * (0.5 + 0.5 * sin(TIME * shut_pulse_speed * TAU));

	// The edges of the panes, seen only by a hole and as one falls.
	float side = min(COLOR.r, min(COLOR.g, COLOR.b));
	float edge = (1.0 - smoothstep(0.0, fwidth(side) * mix(0.8, 1.9, UV2.y) + 0.004, side)) * mix(0.35, 1.0, UV2.x);
	float glint = pow(UV2.y, 3.0);

	float fits = 0.5 + 0.25 * (sin(TIME * 13.0) + sin(TIME * 21.0 + 1.3));
	float left = mix(1.0, worn_light, wear) * (1.0 - worn_flicker * smoothstep(0.7, 1.0, wear) * fits);
	vec4 wall = mix(wall_color, shut_wall_color, red);
	vec4 foot = mix(line_color, shut_line_color, red);
	float low = pow(1.0 - min(up * 2.2, 1.0), 2.0);
	float bands = band(up, 0.36, around, 12.0, band_speed) + band(up, 0.4, around, 30.0, -band_speed)
			+ band(up, 0.72, around, 8.0, -band_speed);
	float body = rim * 0.8 + low * mix(0.4, 0.9, streak) + clear_light + bands * band_light;
	vec3 light = wall.rgb * wall.a * body * pulse * left;
	light += foot.rgb * foot.a * smoothstep(mix(0.025, shut_line_height, red), 0.0, up) * mix(1.0, left, 0.5);

	float pixel = length(fwidth(spot)) * 0.7;
	float cracks = 0.0;
	for (int i = 0; i < 3; i++) {
		cracks = max(cracks, cracks_of(spot, wounds[i], pixel));
	}
	vec4 crack = mix(crack_color, last_crack_color, smoothstep(0.7, 1.0, wear));
	light += crack.rgb * crack.a * crack_light * (cracks + loosened * (0.8 * edge + 0.12 * glint));
	light += vec3(0.9) * pow(min(cracks, 1.0), 4.0);

	for (int i = 0; i < hit_count; i++) {
		float power = hits[i].w;
		float far = distance(spot, hits[i].xyz);
		float reach = power > 1.0 ? 15.0 : mix(1.2, 5.0, power);
		if (far > reach) {
			continue;
		}
		float age = hit_age[i];
		float run = far - age * ring_speed;
		float fade = smoothstep(reach, reach * 0.35, far);
		float wide = ring_width * mix(0.6, 1.5, min(power, 1.0));
		float rings = exp(-run * run / (wide * wide)) + 0.45 * exp(-(run + 0.8) * (run + 0.8) / (wide * wide * 0.5));
		float flash = exp(-far * far / (0.25 + 1.1 * power) - age * 8.0);
		// A few rays out of the place, none as long as the next.
		vec3 beside = normalize(cross(hits[i].xyz, vec3(0.0, 1.0, 0.01)));
		vec3 from = spot - hits[i].xyz;
		float turn = atan(dot(from, normalize(cross(beside, hits[i].xyz))), dot(from, beside));
		float odd = dot(hits[i].xyz, vec3(3.1, 5.7, 4.3));
		float ray = max(sin(turn * 3.0 + odd) * 0.5 + sin(turn * 7.0 - odd * 1.7) * 0.32 + sin(turn * 11.0 + odd * 2.3) * 0.18, 0.0);
		float sparks = pow(ray, 5.0) * 2.2 * exp(-far / (reach * 0.22) - age * 6.0) * smoothstep(0.6, -0.4, run);
		light += hit_color.rgb * hit_color.a * hit_light * power * (rings * fade * 0.7 + flash + sparks);
	}
	light += hit_color.rgb * hit_color.a * jolt * (cracks * 0.9 + rim * 0.5 + 0.05);

	// A crest stands far taller than the light along the ground.
	float tall = smoothstep(0.75, 0.0, up) * mix(0.6, 1.0, streak);
	light = mix(light, shut_crest_color.rgb, shut.y * tall * shut_crest_color.a);
	light = mix(light, open_crest_color.rgb, open.y * tall * open_crest_color.a);

	// A pane on its way down is all edge and glint.
	float falling = step(0.0001, gone);
	light = mix(light, crack.rgb * crack.a * (edge * 1.2 + 0.1 + 0.5 * glint), falling) * (1.0 - smoothstep(0.6, GONE_AFTER, gone));
	ALBEDO = light;
	ALPHA = 1.0;
}
