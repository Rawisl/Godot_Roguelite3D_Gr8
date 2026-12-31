shader_type spatial;
// The body of the lightning sword's dragon (thunder_dragon.tscn), a mesh laid out straight that is bent here along
// the way the dragon flew: spine holds places on that way, `gap` metres apart from the neck to the tuft, as seen
// from the mesh's origin, and in w how far the dragon leaned as it came by. UV.x is where on the spine a vertex
// hangs, UV.y runs round the trunk (see tools/thunder_dragon/sculpt_body.js). Scales overlap like tiles on the back and
// the sides, plates lie on the belly, and light runs up between them from the tail to the head. Only what has come out of the
// sword's lightning yet shows; it breaks up from the tail.
render_mode unshaded, cull_back, shadows_disabled;

#include "res://art/shaders/thunder_sword_dragon.gdshaderinc"

const int PLACES = 64;
uniform vec4 spine[64];
uniform float gap = 0.3;
// Metres of it that are out.
uniform float flown = 100.0;
uniform float body_length = 17.2;
uniform float girth = 1.0;
// Metres a scale is long, scales in a ring round the trunk, metres of a plate on the belly.
uniform float scale_size = 0.17;
uniform float scales_round = 14.0;
uniform float plate_size = 0.15;
uniform vec4 belly_color : source_color = vec4(0.72, 0.56, 1.0, 1.0);
// The light between the scales: metres from one pulse to the next, and metres a second they run.
uniform float pulse_gap = 3.4;
uniform float pulse_speed = 9.0;

varying vec4 what;
varying vec2 on;
varying vec3 along;
varying vec3 across;

void vertex() {
	what = COLOR;
	on = vec2(UV.x, UV.y);
	float f = clamp(UV.x / gap, 0.0, float(PLACES - 1) - 0.001);
	int i = int(f);
	float t = f - float(i);
	vec4 a = spine[max(i - 1, 0)];
	vec4 b = spine[i];
	vec4 c = spine[i + 1];
	vec4 e = spine[min(i + 2, PLACES - 1)];
	if (i == 0) {
		a = b * 2.0 - c;
	}
	vec3 middle = 0.5 * (2.0 * b.xyz + (c.xyz - a.xyz) * t + (2.0 * a.xyz - 5.0 * b.xyz + 4.0 * c.xyz - e.xyz) * t * t + (3.0 * b.xyz - a.xyz - 3.0 * c.xyz + e.xyz) * t * t * t);
	vec3 back = 0.5 * ((c.xyz - a.xyz) + (4.0 * a.xyz - 10.0 * b.xyz + 8.0 * c.xyz - 2.0 * e.xyz) * t + (9.0 * b.xyz - 3.0 * a.xyz - 9.0 * c.xyz + 3.0 * e.xyz) * t * t);
	vec3 ahead = normalize(-back + vec3(0.0, 0.0, 0.0001));
	vec3 left = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	vec3 up = cross(ahead, left);
	float lean = mix(b.w, c.w, t);
	vec3 side = left * cos(lean) + up * sin(lean);
	up = up * cos(lean) - left * sin(lean);
	vec3 held = vec3(VERTEX.xy, VERTEX.z + UV.x) * girth + swayed(COLOR);
	VERTEX = middle + side * held.x + up * held.y + ahead * held.z;
	NORMAL = normalize(side * NORMAL.x + up * NORMAL.y + ahead * NORMAL.z);
	along = (MODELVIEW_MATRIX * vec4(-ahead, 0.0)).xyz;
	across = (MODELVIEW_MATRIX * vec4(cross(NORMAL, ahead), 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 sun = normalize((VIEW_MATRIX * vec4(light_way, 0.0)).xyz);
	float trunk = step(0.75, what.a);
	float deep = (1.0 - smoothstep(0.0, 0.35, what.g)) * step(0.02, what.g) * 0.6;
	// Too small on the screen to be drawn, they would only flicker.
	float seen = 1.0 - smoothstep(0.22, 0.5, fwidth(on.x) / scale_size);
	// The scale that lies on top here: the one of the row before if its round end reaches this far.
	vec2 q = vec2(on.x / scale_size, on.y * scales_round);
	float row = floor(q.x);
	float s = q.x - row + 1.0;
	float w = fract(q.y + 0.5 * mod(row - 1.0, 2.0)) - 0.5;
	float rim = 0.9 + 0.75 * sqrt(max(1.0 - 4.0 * w * w, 0.0)) - s;
	if (rim < 0.0) {
		s -= 1.0;
		w = fract(q.y + 0.5 * mod(row, 2.0)) - 0.5;
		rim = 0.9 + 0.75 * sqrt(max(1.0 - 4.0 * w * w, 0.0)) - s;
	}
	float belly = trunk * (1.0 - smoothstep(0.085, 0.12, abs(on.y - 0.5)));
	float tile = trunk * (1.0 - belly) * seen;
	vec3 bent = normalize(n + (normalize(across) * w * 1.1 + normalize(along) * (s - 0.7) * 0.35) * tile);
	float plate = fract(on.x / plate_size);
	// Dark along the back, each scale dark where it comes out from under the one before.
	float back = trunk * (1.0 - smoothstep(0.06, 0.30, min(on.y, 1.0 - on.y)));
	deep = max(deep, back * 0.62);
	deep = max(deep, tile * (1.0 - smoothstep(0.15, 1.15, s)) * 0.8);
	deep = max(deep, belly * (1.0 - smoothstep(0.0, 0.3, plate)) * 0.6 * seen);
	float between = max(tile * (1.0 - smoothstep(0.0, 0.16, rim)), belly * (1.0 - smoothstep(0.0, 0.14, plate)) * seen);
	float beat = fract((on.x + clock * pulse_speed) / pulse_gap);
	float pulse = smoothstep(0.0, 0.12, beat) * (1.0 - smoothstep(0.12, 0.62, beat));
	vec2 skin = vec2(on.x, on.y * 2.2);
	vec3 bright;
	vec3 rgb = dragon_skin(bent, normalize(VIEW), sun, what, skin, deep, between * max(pulse, flash) * 0.9, bright);
	rgb = mix(rgb, belly_color.rgb, belly * (1.0 - deep) * 0.45);
	rgb = mix(rgb, shade_color.rgb, between * (1.0 - max(pulse, flash)) * 0.7);
	float there = clamp(grown * 1.7 - on.x / body_length * 0.7, 0.0, 1.0) * (1.0 - smoothstep(flown - 0.7, flown, on.x));
	float left = whole(skin, there);
	if (left < 0.0 || is_window(VERTEX, (VIEW_MATRIX * vec4(rider.xyz, 1.0)).xyz, n, normalize(VIEW), FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = mix(bright, rgb, smoothstep(0.0, 0.09, left)) * brightness;
}
