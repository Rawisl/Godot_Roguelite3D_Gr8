shader_type spatial;
// The fur of the Spirit Fox card's foxes: a solid little animal of cold fire. COLOR of the mesh says which fur it is
// (PassiveShapes.fox): r light fur, g eyes and nose, b the dark stockings. UV.y runs from the nose, 0, to the tips of the tails, 1;
// from tail_from on the brushes sway and their ends lick up like flames. COLOR.a is 1/8 to 4/8 on the four legs, which are
// part of the body and bend at the hip, the knee and the ankle, so they never come off it.
render_mode unshaded, cull_back, shadows_disabled;

// Palette `spirit_fox`.
uniform vec4 fur_dark : source_color = vec4(0.05, 0.17, 0.5, 1.0);
uniform vec4 fur_color : source_color = vec4(0.16, 0.5, 0.98, 1.0);
uniform vec4 fur_light : source_color = vec4(0.82, 0.95, 1.0, 1.0);
uniform vec4 stocking_color : source_color = vec4(0.04, 0.1, 0.34, 1.0);
uniform vec4 eye_color : source_color = vec4(1.0, 0.86, 0.42, 1.0);
uniform vec4 rim_color : source_color = vec4(0.62, 0.9, 1.0, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform float tail_from : hint_range(0.0, 1.0) = 0.5;
// Metres the tips of the tails sway.
uniform float sway = 0.13;
// How much of the very tips is torn into licks.
uniform float torn : hint_range(0.0, 1.0) = 0.7;
// 0 calm to 1 about to strike: brighter and hotter.
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float game_time = 0.0;
// Per leg: the turn of the thigh, of the shin against it and of the paw against that, round X. SpiritFox works them out.
uniform vec3 bends[4];
uniform vec3 hips[4];
uniform float thigh = 0.25;
uniform float shin = 0.25;
// How the back is bent, in radians a metre: to the left along the curve it runs, and up as it gathers its legs. Its middle stays.
uniform float curl = 0.0;
uniform float arch = 0.0;
const float SPINE = 0.57;

varying vec3 way_out;

// Turns point and way round X by angle, about a pivot at that height of the leg.
void bend(inout vec3 point, inout vec3 way, float height, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	point.y -= height;
	point.yz = vec2(point.y * c - point.z * s, point.y * s + point.z * c);
	point.y += height;
	way.yz = vec2(way.y * c - way.z * s, way.y * s + way.z * c);
}

void vertex() {
	int leg = int(round(COLOR.a * 8.0)) - 1;
	if (leg < 4) {
		vec3 at = VERTEX - hips[leg];
		float down = at.y;
		bend(at, NORMAL, -thigh - shin, bends[leg].z * smoothstep(-thigh - shin + 0.03, -thigh - shin - 0.02, down));
		bend(at, NORMAL, -thigh, bends[leg].y * smoothstep(-thigh + 0.05, -thigh - 0.05, down));
		// The top of the thigh stays in the flank.
		bend(at, NORMAL, 0.0, bends[leg].x * smoothstep(0.12, -0.02, down));
		VERTEX = at + hips[leg];
	}
	float back = smoothstep(tail_from, 1.0, UV.y);
	VERTEX.x += sin(UV.y * 6.0 - game_time * 5.0 + VERTEX.x * 2.0) * sway * back;
	VERTEX.y += cos(UV.y * 5.0 - game_time * 3.6 + VERTEX.x * 3.0) * sway * 0.45 * back;
	// Slice by slice along the back; a leg goes with the slice its hip is in, and stays upright.
	float slice = leg < 4 ? hips[leg].z : VERTEX.z;
	vec3 off = VERTEX - vec3(0.0, SPINE, slice);
	float nod = leg < 4 ? 0.0 : arch * slice;
	off.yz = vec2(off.y * cos(nod) - off.z * sin(nod), off.y * sin(nod) + off.z * cos(nod));
	NORMAL.yz = vec2(NORMAL.y * cos(nod) - NORMAL.z * sin(nod), NORMAL.y * sin(nod) + NORMAL.z * cos(nod));
	float aside = -curl * slice;
	off.xz = vec2(off.x * cos(aside) + off.z * sin(aside), off.z * cos(aside) - off.x * sin(aside));
	NORMAL.xz = vec2(NORMAL.x * cos(aside) + NORMAL.z * sin(aside), NORMAL.z * cos(aside) - NORMAL.x * sin(aside));
	VERTEX = off + vec3(-curl * slice * slice * 0.5, SPINE - arch * slice * slice * 0.5, slice * (1.0 - aside * aside / 6.0));
	way_out = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float back = smoothstep(tail_from, 1.0, UV.y);
	float fire = texture(matter, UV * vec2(2.0, 1.4) - vec2(0.0, game_time * 0.8)).r;
	if (fire < smoothstep(0.88, 1.0, UV.y) * torn) {
		discard;
	}
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	// Lit from above, in soft steps like the rest of the field.
	float lit = 0.5 + 0.5 * normalize(way_out).y;
	lit = smoothstep(0.25, 0.5, lit) * 0.45 + smoothstep(0.62, 0.9, lit) * 0.55;
	vec3 color = mix(fur_dark.rgb, fur_color.rgb, clamp(lit + heat * 0.3, 0.0, 1.0));
	color = mix(color, stocking_color.rgb * (0.7 + 0.6 * lit), COLOR.b);
	color = mix(color, fur_light.rgb * (0.72 + 0.28 * lit), COLOR.r);
	// Fire runs back along the fur, strongest in the tails.
	color += rim_color.rgb * fire * fire * (0.06 + 0.34 * back + 0.5 * heat) * (1.0 - COLOR.r * 0.6);
	color = mix(color, rim_color.rgb, edge * (0.75 + 0.25 * heat));
	color = mix(color, eye_color.rgb, COLOR.g);
	ALBEDO = color;
}
