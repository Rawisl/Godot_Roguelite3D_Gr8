extends Node3D
## What the Inferno bosses' moves are made with: a clock a move waits on, points carried by bones, the
## ground warnings, and their fire, beams and flying rock. boss_moves.gd and dragon_fight_moves.gd fight
## with it; the preview bench (tools/inferno/boss_preview.gd) acts the same moves out on a stand-in hero.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const CaveFx := preload("res://levels/cave/enemies/cave_fx.gd")
const KIND := &"inferno_boss"
## The middle of what the talons hold, in the bone of the hand.
const TALON_GRIP := Vector3(0.08, -0.72, 0.57)
## Fire over whoever burns.
const ABLAZE := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float lick = 0.5 + 0.5 * sin(at.y * 14.0 - TIME * 16.0 + sin(at.x * 11.0 + TIME * 7.0) * 1.8);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(1.0, 0.2, 0.02), vec3(1.0, 0.7, 0.2), lick);
	ALPHA = 0.2 + 0.35 * lick + 0.4 * rim;
}"
## Fire turning about its own middle, for the side of a CylinderMesh.
const TWISTER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float spin = 7.0;
uniform float fade = 1.0;
uniform vec3 deep = vec3(0.75, 0.07, 0.01);
uniform vec3 bright = vec3(1.0, 0.72, 0.22);
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	float up = 1.0 - UV.y * 2.0;
	VERTEX.xz += vec2(sin(TIME * 3.1 + up * 4.0), cos(TIME * 2.6 + up * 3.4)) * 0.35 * up;
}
void fragment() {
	float up = 1.0 - UV.y * 2.0;
	float a = UV.x * 6.28318 + TIME * spin + up * 6.0;
	float n = noise(vec3(cos(a) * 2.2, sin(a) * 2.2, up * 5.0 - TIME * 2.2));
	n = n * 0.65 + 0.35 * noise(vec3(cos(a) * 5.0, sin(a) * 5.0, up * 11.0 - TIME * 4.0));
	float flame = smoothstep(0.42, 0.72, n);
	ALBEDO = mix(deep, bright, smoothstep(0.5, 0.85, n + 0.15 * (1.0 - up)));
	ALPHA = flame * fade * smoothstep(1.0, 0.7, up) * smoothstep(0.05, 0.6, abs(dot(NORMAL, VIEW))) * 0.75;
}"
## Black rock with fire in its cracks, hottest at the foot.
const FIRE_ROCK := "shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float vein = abs(sin(at.x * 11.0 + sin(at.y * 9.0) * 1.7) * cos(at.z * 10.0 + at.y * 7.0));
	float heat = smoothstep(0.3, 0.0, vein) * (1.0 - at.y * 0.7) + smoothstep(0.35, 0.0, at.y) * 0.8;
	ALBEDO = vec3(0.13, 0.09, 0.09);
	ROUGHNESS = 1.0;
	EMISSION = mix(vec3(0.9, 0.14, 0.02), vec3(1.0, 0.7, 0.2), heat * 0.6) * heat * 1.5;
}"
## The middle of the sabre and its point, in the bone of the hand that holds it.
const SABRE_MID := Vector3(-0.51, -0.011, 0.829)
const SABRE_TIP := Vector3(-0.992, 0.913, 1.975)
## The fallen knights' embers, brightest round the edges of them.
const GHOST := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = vec3(1.0, 0.36, 0.08);
	ALPHA = rim * (0.6 + 0.2 * sin(TIME * 5.0));
}"
## Cloth alight. COLOR carries where each corner hangs at rest, and how far down the cloth it is.
const BURNING := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float burn = 0.0;
uniform float puff = 0.0;
varying vec4 rest;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	rest = COLOR;
	VERTEX += NORMAL * (0.03 + puff * COLOR.a * (0.6 + 0.4 * sin(TIME * 13.0 + COLOR.r * 40.0)));
}
void fragment() {
	vec2 p = rest.rg * 34.0;
	float n = 0.6 * noise(vec2(p.x, p.y + TIME * 6.0)) + 0.4 * noise(vec2(p.x * 2.3, p.y * 2.0 + TIME * 11.0));
	float lit = smoothstep(1.0 - burn, 1.25 - burn, n * 0.5 + rest.a * 0.75);
	ALBEDO = mix(vec3(0.85, 0.1, 0.01), vec3(1.0, 0.75, 0.25), smoothstep(0.35, 0.75, n));
	ALPHA = lit * (0.45 + 0.55 * n) * (puff == 0.0 ? 1.0 : 0.5);
}"
## The pole a little short of the cloth, and its point, in the bone of the standard.
const POLE_MID := Vector3(0.51, 2.55, 0.0)
const POLE_TIP := Vector3(0.73, 3.63, 0.0)
## A lick of fire: a sheet turned to the camera, torn by rising noise and eaten away as it ages (the
## alpha of its colour). Hot where it is whole, red where it is nearly gone.
const LICK := "shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float heat = 1.0;
uniform float cover = 0.35;
varying flat float own;
void vertex() {
	own = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 across = INV_VIEW_MATRIX[0].xyz;
	vec3 up = normalize(mix(INV_VIEW_MATRIX[1].xyz, vec3(0.0, 1.0, 0.0), 0.6));
	vec3 at = MODEL_MATRIX[3].xyz + across * VERTEX.x * size.x + up * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float high = 1.0 - UV.y;
	vec2 spot = vec2(UV.x * 0.3 + own * 7.0, UV.y * 0.22 + own * 3.0 + TIME * 0.55);
	float torn = texture(noise_map, spot).r * 0.6 + texture(noise_map, spot * 2.3 + own).r * 0.4;
	float x = (UV.x * 2.0 - 1.0) + (torn - 0.5) * 1.5 * high + (own - 0.5) * 0.9 * high * high;
	float wide = 0.85 * pow(high + 0.02, 0.35) * pow(1.0 - high, 0.6) * 1.35;
	float body = 1.0 - abs(x) / max(wide, 0.02);
	float left = body * 1.2 - torn * 0.9 - (1.0 - COLOR.a) * 0.75 + 0.22;
	float seen = smoothstep(0.0, 0.22, left) * smoothstep(0.0, 0.3, high + (torn - 0.5) * 0.3) * smoothstep(0.0, 0.25, COLOR.a);
	float hot = clamp(left * 1.25 * heat + (COLOR.a - 0.5) * 0.35 - high * 0.25, 0.0, 1.0);
	vec3 fire = mix(vec3(0.55, 0.03, 0.0), vec3(1.0, 0.27, 0.02), smoothstep(0.0, 0.35, hot));
	fire = mix(fire, vec3(1.0, 0.66, 0.14), smoothstep(0.35, 0.7, hot));
	fire = mix(fire, vec3(1.0, 0.95, 0.68), smoothstep(0.75, 1.0, hot));
	ALBEDO = fire * seen;
	ALPHA = seen * mix(cover, 0.9, hot);
}"
## Its mouth, from the head bone, in the model's own units.
const MOUTH := Vector3(0, -44, 28)
## The beam: a dark red rod with a hot heart, its skin crawling away from the mouth.
const BEAM := "shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, shadows_disabled, depth_draw_always;
uniform sampler2D noise_map : repeat_enable;
uniform float fade = 1.0;
uniform float reach = 10.0;
uniform float hot = 0.0;
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grain = texture(noise_map, vec2(UV.x * 2.0, UV.y * reach * 0.16 + TIME * 4.0)).r;
	float core = smoothstep(0.72, 0.98, facing + (grain - 0.5) * 0.25);
	float body = smoothstep(0.1, 0.55, facing + (grain - 0.5) * 0.5);
	vec3 red = mix(vec3(0.06, 0.0, 0.004), vec3(0.24, 0.0, 0.006), body);
	red *= 1.0 + hot * 1.6;
	vec3 heart = mix(vec3(0.58, 0.03, 0.02), vec3(1.0, 0.1, 0.05), hot);
	float thread = smoothstep(0.9, 1.0, facing + (grain - 0.5) * 0.12) * hot;
	ALBEDO = (mix(red, heart, core) + vec3(0.1, 0.42, 0.3) * thread) * body * fade;
	ALPHA = body * fade * mix(0.7, 0.95, core);
	if (body < 0.2) {
		discard;  // it leaves its depth, so what hangs round it shows only in front of it
	}
}"
## The red air round a beam from the ground, over the same rod grown thicker, torn along its way.
const BEAM_GLOW := "shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float fade = 1.0;
uniform float reach = 10.0;
uniform float grow = 0.5;
void vertex() { VERTEX.xz += normalize(NORMAL.xz) * grow; }  // across only: the rod is stretched along its way
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grain = texture(noise_map, vec2(UV.x * 3.0, UV.y * reach * 0.09 + TIME * 5.0)).r;
	ALBEDO = vec3(0.95, 0.03, 0.02) * facing * facing * (0.25 + grain * 0.7) * fade;
}"
const BLOOD := Color(0.6, 0.01, 0.02)
## The ground burnt open, after the hole the laser cannon burns (tower_laser_hole on week16/tower-skills): a dark
## pit with glowing cracks and a molten rim. `spread` opens it from the middle out, `heat` over one makes it flare.
const PIT := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float radius = 5.0;
uniform float spread = 0.0;
uniform float heat = 0.4;
uniform float fade = 1.0;
varying vec2 spot;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), s.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), s.x), s.y);
}
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float ragged = 0.07 * noise(spot * 2.2) + 0.05 * noise(spot * 5.0);
	float r = length(spot) / radius + ragged;
	float open = max(spread, 0.001);
	float inside = 1.0 - smoothstep(open - 0.03, open, r);
	float rim = smoothstep(open - 0.2, open - 0.03, r) * inside;
	float n = noise(spot * 1.5 + vec2(0.0, TIME * 0.25));
	float fine = noise(spot * 3.6 + vec2(TIME * 0.3, 7.0));
	float crack = max(1.0 - smoothstep(0.0, 0.075, abs(n - 0.5)), (1.0 - smoothstep(0.0, 0.06, abs(fine - 0.5))) * 0.6);
	float glow = 0.3 * smoothstep(0.24, 0.0, abs(n - 0.5));
	float hot = clamp((rim * (0.55 + 0.7 * n) + (crack * 0.85 + glow) * inside) * (0.45 + 0.75 * heat), 0.0, 1.0);
	vec3 molten = mix(vec3(0.75, 0.07, 0.01), mix(vec3(1.0, 0.36, 0.06), vec3(1.0, 0.84, 0.48), hot * hot), smoothstep(0.1, 0.6, hot));
	ALBEDO = mix(vec3(0.028, 0.01, 0.008), molten, smoothstep(0.02, 0.5, hot) * mix(0.3, 1.0, fade));
	ALPHA = inside * mix(0.93, 1.0, hot) * smoothstep(0.0, 0.4, fade);
}"
## The dragon's own fire on the ground: deep red, long slow tongues over charred earth.
const BURNT_GROUND := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float radius = 1.0;
uniform float fade = 1.0;
varying vec2 spot;
varying vec2 place;
void vertex() {
	spot = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;  // patches side by side burn as one
}
void fragment() {
	vec2 q = place * 0.13;
	float swell = texture(noise_map, q + vec2(TIME * 0.02, 0.0)).r;
	float a = texture(noise_map, q * 1.9 + swell * 0.3 - vec2(0.0, TIME * 0.07)).r;
	float b = texture(noise_map, q * 4.3 - swell * 0.4 + vec2(TIME * 0.05, -TIME * 0.12)).r;
	float body = a * 0.65 + b * 0.35;
	float tongue = pow(clamp(1.0 - abs(body - 0.5) * 5.0, 0.0, 1.0), 1.6);
	float inside = 1.0 - smoothstep(0.6, 0.86, length(spot) / radius + (b - 0.5) * 0.55);
	vec3 fire = mix(vec3(0.07, 0.003, 0.003), vec3(0.5, 0.012, 0.006), smoothstep(0.25, 0.6, body));
	fire = mix(fire, vec3(0.95, 0.075, 0.012), tongue);
	fire = mix(fire, vec3(1.0, 0.34, 0.06), smoothstep(0.78, 1.0, tongue) * smoothstep(0.45, 0.8, b));
	ALBEDO = fire;
	ALPHA = inside * fade * 0.96;
}"
## A thin torn wave of heat running outward over a disc one metre in radius.
const SHOCK := "shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float run = 0.0;
uniform vec3 deep = vec3(1.0, 0.25, 0.03);
uniform vec3 bright = vec3(1.0, 0.8, 0.45);
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float angle = atan(spot.y, spot.x) / 6.2831853;
	float torn = texture(noise_map, vec2(angle * 4.0, run * 0.4)).r;
	float back = run - length(spot) - (torn - 0.5) * 0.07;
	float line = smoothstep(-0.012, 0.0, back) * exp(-max(back, 0.0) * 26.0);
	float trail = smoothstep(-0.012, 0.0, back) * exp(-max(back, 0.0) * 7.0) * torn * 0.4;
	float seen = (line + trail) * (1.0 - run * run) * step(length(spot), 1.0);
	ALBEDO = mix(deep, bright, line) * seen;
	ALPHA = seen * 0.6;
}"
## A clear shell of fire, the same as its wings of fire, over a body of rings from the nose (UV.y 0) back (1).
const COMET := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	float back = UV.y;
	float a = UV.x * 6.28318;
	vec2 round_ = vec2(cos(a), sin(a));
	float swell = noise(vec3(round_ * 1.5, back * 4.0 - TIME * 4.0)) - 0.5;
	float n = noise(vec3(round_ * 2.6 + swell * 0.8, back * 6.0 - TIME * 8.0)) * 0.58
		+ noise(vec3(round_ * 6.0 - swell, back * 12.0 - TIME * 14.0)) * 0.42;
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	// Whole over the point, burning through along the sides, torn into tongues behind.
	float left = n + mix(0.42, 0.12, smoothstep(0.0, 0.4, back)) - 0.62 * smoothstep(0.5, 1.0, back);
	float flame = smoothstep(0.4, 0.66, left);
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.24, 0.02), smoothstep(0.42, 0.7, left));
	ALBEDO = mix(fire, vec3(1.0, 0.7, 0.24), smoothstep(0.74, 1.0, left));
	ALPHA = flame * fade * mix(0.5, 0.75, rim) * smoothstep(0.0, 0.25, 1.0 - rim) * smoothstep(1.0, 0.88, back);
}"
## A wing of nothing but fire. UV.x runs over the fingers, one unit from each to the next and one more to the body;
## UV.y from the wrist out past the tips.
const FIRE_WING := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	float out_ = UV.y;
	// One fire burning upward through the whole wing, not a tongue to each finger.
	vec3 rise = spot - vec3(0.0, TIME * 3.4, 0.0);
	vec3 bent = rise + (noise(spot * 0.8 - vec3(0.0, TIME * 1.5, 0.0)) - 0.5) * 1.4;
	float n = noise(bent * vec3(1.3, 0.75, 1.3)) * 0.6 + noise(bent * vec3(3.2, 1.7, 3.2) - vec3(0.0, TIME * 2.0, 0.0)) * 0.4;
	float finger = abs(UV.x - round(UV.x));
	float bone = exp(-finger * 9.0) * smoothstep(0.95, 0.4, out_) * step(UV.x, 3.4);
	float left = n + 0.34 - 0.85 * out_ * out_ + bone * 0.16;
	float flame = smoothstep(0.36, 0.62, left);
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.27, 0.02), smoothstep(0.4, 0.66, left));
	ALBEDO = mix(fire, vec3(1.0, 0.75, 0.28), smoothstep(0.72, 1.05, left));
	ALPHA = flame * fade * 0.7 * smoothstep(1.0, 0.88, out_);
}"
## A red circle hung across the beam's way: a hard rim, a thin one inside it and marks running round between them.
const HALO := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seen = 0.0;
uniform float flare = 0.0;
uniform float turn = 1.0;
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float r = length(spot);
	float angle = atan(spot.y, spot.x) / 6.2831853 + TIME * 0.22 * turn;
	float rim = exp(-abs(r - 0.93) * 55.0) + 0.45 * exp(-abs(r - 0.93) * 11.0);
	float inner = exp(-abs(r - 0.7) * 80.0) * step(0.18, fract(angle * 3.0));
	float marks = smoothstep(0.42, 0.5, abs(fract(angle * 24.0) - 0.5)) * smoothstep(0.73, 0.76, r) * smoothstep(0.88, 0.85, r);
	float lit = (rim + inner * 0.9 + marks * 0.7) * step(r, 1.0);
	ALBEDO = mix(vec3(0.8, 0.012, 0.02), vec3(1.0, 0.3, 0.22), clamp(rim * 0.4 + flare * 0.4, 0.0, 1.0));
	ALPHA = clamp(lit, 0.0, 1.0) * seen;
}"
## When each shot goes off in the clips laser_air and laser (dragon_anims.AIR_SHOTS and GROUND_SHOT).
const AIR_SHOTS := [1.2, 1.85, 2.5]
const GROUND_SHOT := 2.0
## The raking beam (dragon_anims.RAKE).
const RAKE := {"lit": 1.5, "across": 3.3, "turn": 3.6, "back": 5.4, "spent": 5.7, "again": 8.7, "shot": 11.0}
## The burning wing's shape at its widest, the left one: the ways of the arm, the forearm and the four fingers, and
## how long each is in the model's units (after dragon_stand's own wing).
const WING_WAYS := [Vector3(0.74, 0.62, 0.05), Vector3(0.74, 0.66, -0.05), Vector3(0.66, 0.6, -0.45), Vector3(0.6, 0.24, -0.76),
	Vector3(0.44, -0.08, -0.9), Vector3(0.22, -0.3, -0.93)]
const WING_LENGTHS := [98.0, 91.0, 250.0, 248.0, 215.0, 190.0]
## The game's own answer to a hit (art/vfx/hit_reaction_manager.gd).
const HIT_FLASH: Material = preload("res://art/materials/hit_flash.tres")

var _token := 0
var _time := 0.0
var _stage: Node3D
var _boss: Node3D
var _boss_anim: AnimationPlayer
var _bones: Skeleton3D
var _home := Vector3.ZERO
var _hero: Node3D
var _glows: Array = []  # [node, bone name, offset in the bone]
var _bareheaded := false  # Tàn Kỳ has thrown its helmet away
var _roll_till := 0.0  # the hero is rolling until then: the raked beam passes over them
var _borrowed: Array[Node] = []  # nodes a move hangs on the boss itself
var _note: Label
## The view the effects push about; a fight turns the push into a shake.
var _camera: Camera3D


## The meshes of its own body. In a fight what its moves hang about it is under it too, beside its Model.
func _body_meshes() -> Array:
	var model := _boss.get_node_or_null(^"Model")
	return (model if model != null else _boss).find_children("*", "MeshInstance3D", true, false)


## Waits until the showing has run this long; false when another took its place meanwhile.
func _until(seconds: float) -> bool:
	var token := _token
	while token == _token and _time < seconds:
		await get_tree().process_frame
	return token == _token


func _say(text: String) -> void:
	_note.text = text


func _at(x: float, z: float, y := 0.0) -> Vector3:
	return _home + Vector3(x, y, z)


func _bone(bone: String) -> Vector3:
	return _on_bone(bone, Vector3.ZERO)


## A point carried by a bone, given in the bone's own frame.
func _on_bone(bone: String, offset: Vector3) -> Vector3:
	return _bones.global_transform * (_bones.get_bone_global_pose(_bones.find_bone(bone)) * offset)


func _boss_play(clip: String, then := "idle") -> void:
	_boss_anim.stop()
	_boss_anim.clear_queue()
	_boss_anim.play(clip, 0.2)
	if then != "":
		_boss_anim.queue(then)


func _boss_flash(material: Material) -> void:
	for mesh: GeometryInstance3D in _body_meshes():
		mesh.material_overlay = material


func _face(node: Node3D, target: Vector3) -> void:
	var way := target - node.position
	if Vector2(way.x, way.z).length() > 0.05:
		node.rotation.y = atan2(way.x, way.z)


func _tag(at: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 72
	label.outline_size = 16
	label.pixel_size = 0.008
	label.modulate = color
	_stage.add_child(label)
	label.global_position = at
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 0.9, 0.9)
	tween.tween_callback(label.queue_free)


## A line of text that stays over something until changed.
func _plate(at: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 60
	label.outline_size = 14
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.75, 0.4)
	_stage.add_child(label)
	label.global_position = at
	return label


func _warn_ring(at: Vector3, radius: float, seconds: float) -> void:
	EventBus.telegraph_started.emit(KIND, at, radius, seconds)


func _warn_sector(at: Vector3, yaw: float, reach: float, arc: float, seconds: float) -> void:
	EventBus.melee_telegraph_started.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)), reach, arc, 0.0, seconds)


func _warn_box(at: Vector3, yaw: float, length: float, width: float, seconds: float) -> void:
	EventBus.melee_telegraph_started.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)), length, 0.0, width, seconds)


func _turn_warning(at: Vector3, yaw: float) -> void:
	EventBus.telegraph_turned.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)))


func _ball(at: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.material_override = material
	_stage.add_child(node)
	node.global_position = at
	return node


func _lob(node: Node3D, to: Vector3, seconds: float, height: float, landed: Callable) -> void:
	var from := node.global_position
	var tween := node.create_tween()
	tween.tween_method(func(u: float) -> void:
		node.global_position = from.lerp(to, u) + Vector3.UP * height * 4.0 * u * (1.0 - u), 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		landed.call()
		node.queue_free())


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


## The blade's path from one moment to another, left burning in the air for so long.
func _blade_trail(from: float, to: float, linger: float, bone := "hand_R", middle := SABRE_MID,
		tip := SABRE_TIP) -> void:
	if not await _until(from):
		return
	var path := ImmediateMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = path
	var material := CaveFx.glow_material(Color(1.0, 0.55, 0.16, 0.95))
	node.material_override = material
	_stage.add_child(node)
	var points: Array[Vector3] = []
	while _time < to:
		points.append(_on_bone(bone, middle))
		points.append(_on_bone(bone, tip))
		if points.size() >= 4:
			path.clear_surfaces()
			path.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for i in points.size():
				var along := float(i / 2) / float(points.size() / 2 - 1)
				path.surface_set_color(Color(1.0, 0.35 + 0.6 * (i % 2), 0.1 + 0.5 * (i % 2), (0.15 + 0.85 * (i % 2)) * (0.35 + 0.65 * along)))
				path.surface_add_vertex(points[i])
			path.surface_end()
		if not await _until(_time + 0.001):
			return
	var tween := node.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, linger).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)


func _shaded(code: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = code
	return material


func _fire_rock(at: Vector3, height: float, lean: Vector3, material: Material, stay: float) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = CaveFx.spike_mesh()
	rock.material_override = material
	_stage.add_child(rock)
	rock.position = at
	rock.basis = Basis(Vector3.UP.cross(lean).normalized(), lean.length()) * Basis(Vector3.UP, randf() * TAU)
	var full := Vector3(height * 0.5, height, height * 0.5)
	var low := Vector3(full.x, 0.01, full.z)
	rock.scale = low
	var tween := rock.create_tween()
	tween.tween_property(rock, "scale", full, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(stay)
	tween.tween_property(rock, "scale", low, 0.4).set_ease(Tween.EASE_IN)
	tween.tween_callback(rock.queue_free)


## A twister of fire. shells: [radius at the foot, at the top, height, how fast it turns] of each.
func _twister(at: Vector3, shells: Array, spread: float) -> Node3D:
	var root := Node3D.new()
	_stage.add_child(root)
	root.position = at
	for shell: Array in shells:
		var side := CylinderMesh.new()
		side.bottom_radius = shell[0]
		side.top_radius = shell[1]
		side.height = shell[2]
		side.radial_segments = 28
		side.rings = 14
		side.cap_top = false
		side.cap_bottom = false
		var node := MeshInstance3D.new()
		node.mesh = side
		var material := _shaded(TWISTER)
		material.set_shader_parameter(&"spin", shell[3])
		material.set_shader_parameter(&"fade", 1.0)
		node.material_override = material
		node.position.y = shell[2] * 0.5
		root.add_child(node)
	var sparks := Fx.rising(spread, int(25 * spread), Fx.FIRE, 1.1, 0.14)
	sparks.initial_velocity_max = 6.0
	sparks.initial_velocity_min = 3.0
	root.add_child(sparks)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 3.0
	light.omni_range = 9.0
	light.position.y = 1.5
	root.add_child(light)
	root.scale = Vector3.ONE * 0.05
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


func _end_twister(storm: Node3D) -> void:
	var dying := storm.create_tween().set_parallel()
	dying.tween_property(storm, "scale", Vector3(1.25, 0.3, 1.25), 0.45)
	for shell: MeshInstance3D in storm.find_children("*", "MeshInstance3D", false, false):
		dying.tween_property(shell.material_override, "shader_parameter/fade", 0.0, 0.45)
	dying.chain().tween_callback(storm.queue_free)


## Lays fire over the standard's cloth: its own faces again, on the same bones, twice. Returns what
## burns, for its "burn" to be turned up.
func _light_standard() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for body: MeshInstance3D in _body_meshes():
		if body.skin == null:
			continue
		var cloth: Array[int] = []
		for bind in body.skin.get_bind_count():
			var bone := String(body.skin.get_bind_name(bind))
			if bone == "":
				bone = _bones.get_bone_name(body.skin.get_bind_bone(bind))
			if bone.begins_with("banner"):
				cloth.append(bind)
		var mesh := ArrayMesh.new()
		for surface in body.mesh.get_surface_count():
			var arrays := body.mesh.surface_get_arrays(surface)
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var each := bones.size() / points.size()
			var hung := PackedFloat32Array()
			var colors := PackedColorArray()
			for i in points.size():
				var share := 0.0
				for k in each:
					if bones[i * each + k] in cloth:
						share += weights[i * each + k]
				hung.append(share)
				colors.append(Color(points[i].x * 0.2 + 0.3, points[i].y * 0.2, 0.5, clampf((4.4 - points[i].y) / 1.6, 0.0, 1.0)))
			var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if faces.is_empty():
				faces = PackedInt32Array(range(points.size()))
			var kept := PackedInt32Array()
			for i in range(0, faces.size(), 3):
				if hung[faces[i]] + hung[faces[i + 1]] + hung[faces[i + 2]] > 1.5:
					kept.append_array([faces[i], faces[i + 1], faces[i + 2]])
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
			arrays[Mesh.ARRAY_COLOR] = colors
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
					Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if each == 8 else 0)
		if mesh.get_surface_count() == 0:
			continue
		for puff: float in [0.0, 0.2, -0.2]:
			var fire := MeshInstance3D.new()
			fire.mesh = mesh
			fire.skin = body.skin
			var material := _shaded(BURNING)
			material.set_shader_parameter(&"puff", puff)
			material.set_shader_parameter(&"burn", 0.0)
			fire.material_override = material
			fire.transform = body.transform
			fire.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
			body.get_parent().add_child(fire)
			fire.skeleton = fire.get_path_to(_bones)
			_borrowed.append(fire)
			out.append(material)
	return out


## One of the three winds: one easy sway either side of a straight way to a spot chosen before it left.
func _send_wind(storm: Node3D, to: Vector3, seconds: float, turn: float) -> void:
	var from := storm.position
	var ahead := (to - from).normalized()
	var side := ahead.cross(Vector3.UP)
	var tween := storm.create_tween()
	tween.tween_method(func(u: float) -> void:
		storm.position = from.lerp(to, u) + side * sin(u * TAU) * 0.8 * turn, 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		Fx.blast(_stage, to, 1.3)
		Fx.fire_floor(_stage, to, 1.2, 1.2)
		_end_twister(storm))


## One layer of the fire that is Tàn Kỳ's head. follow: it stays with the head instead of trailing.
func _licks(amount: int, life: float, size: Vector2, radius: float, speed: float, heat: float, follow: bool) -> CPUParticles3D:
	var fire := CPUParticles3D.new()
	fire.amount = amount
	fire.lifetime = life
	fire.local_coords = follow
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0, size.y * 0.3, 0)
	var material := _shaded(LICK)
	material.set_shader_parameter("noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter("heat", heat)
	quad.material = material
	fire.mesh = quad
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = radius
	fire.direction = Vector3.UP
	fire.spread = 34.0
	fire.gravity = Vector3.UP * speed
	fire.initial_velocity_min = speed * 0.6
	fire.initial_velocity_max = speed * 1.2
	fire.scale_amount_min = 0.55
	fire.scale_amount_max = 1.35
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.55))
	swell.add_point(Vector2(0.25, 1.0))
	swell.add_point(Vector2(1.0, 0.45))
	fire.scale_amount_curve = swell
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.3), Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	fire.color_ramp = fade
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fire


## Fire roaring out of the empty collar: a dense hot heart that keeps to the head, tall tongues that
## trail behind it as it moves, and embers.
func _burn_head() -> void:
	var embers := Fx.rising(0.28, 40, Fx.GOLD, 0.9, 0.09)
	embers.initial_velocity_min = 1.2
	embers.initial_velocity_max = 3.0
	embers.spread = 32.0
	embers.local_coords = false
	for layer: Array in [
			[_licks(60, 0.62, Vector2(0.8, 0.95), 0.3, 1.7, 0.8, false), Vector3(0, 0.2, -0.05)],
			[_licks(40, 0.42, Vector2(0.85, 0.85), 0.24, 0.8, 1.25, true), Vector3(0, -0.02, 0.05)],
			[embers, Vector3(0, 0.45, 0)]]:
		_stage.add_child(layer[0])
		_glows.append([layer[0], "head", layer[1]])


## Keeps the helmet off whatever clip plays: only Cờ Tàn's own clip has it so.
func _keep_bare() -> void:
	if _bareheaded:
		_bones.set_bone_pose_scale(_bones.find_bone("helm"), Vector3.ONE * 0.001)


## Tàn Kỳ's helmet as a thing of its own, about its own middle: the faces its bone carries.
func _loose_helm() -> Node3D:
	var helm := Node3D.new()
	var pivot := _bones.get_bone_global_rest(_bones.find_bone("helm")).origin + Vector3(0, 0.35, 0)
	for body: MeshInstance3D in _body_meshes():
		if body.skin == null:
			continue
		var bind := -1
		for i in body.skin.get_bind_count():
			var bone := body.skin.get_bind_name(i)
			if bone == &"helm" or (bone == &"" and body.skin.get_bind_bone(i) == _bones.find_bone("helm")):
				bind = i
		for surface in body.mesh.get_surface_count():
			var from := body.mesh.surface_get_arrays(surface)
			var spots: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = from[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = from[Mesh.ARRAY_WEIGHTS]
			@warning_ignore("integer_division")
			var each := bones.size() / spots.size()
			var faces := PackedInt32Array()
			for corner: int in from[Mesh.ARRAY_INDEX]:
				for k in each:
					if bones[corner * each + k] == bind and weights[corner * each + k] > 0.5:
						faces.append(corner)
			if faces.is_empty():
				continue
			for i in spots.size():
				spots[i] -= pivot
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			for part: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]:
				arrays[part] = from[part]
			arrays[Mesh.ARRAY_VERTEX] = spots
			arrays[Mesh.ARRAY_INDEX] = faces
			var shell := MeshInstance3D.new()
			shell.mesh = ArrayMesh.new()
			(shell.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			shell.material_override = body.get_active_material(surface)
			helm.add_child(shell)
	_stage.add_child(helm)
	return helm


## The helmet out of its hand: a tumbling throw to its right, a bounce, and it lies there.
func _throw_helm(from: Vector3) -> void:
	var helm := _loose_helm()
	helm.position = from
	var first := _at(-4.0, 2.0, 0.42)
	var last := _at(-5.0, 2.5, 0.42)
	var fall := _stage.create_tween()
	fall.tween_method(func(u: float) -> void:
		helm.position = from.lerp(first, u) + Vector3.UP * 2.8 * u * (1.0 - u)
		helm.rotation = Vector3(0.4, 0.3, 1.2).lerp(Vector3(3.0, 0.8, 5.6), u), 0.0, 1.0, 0.55)
	fall.tween_callback(func() -> void: Fx.ring(_stage, first, 0.9, Fx.GOLD, 0.3, 0.2))
	fall.tween_method(func(u: float) -> void:
		helm.position = first.lerp(last, u) + Vector3.UP * 1.6 * u * (1.0 - u)
		helm.rotation = Vector3(3.0, 0.8, 5.6).lerp(Vector3(TAU, 1.0, 7.6), u), 0.0, 1.0, 0.4)


func _crater_mouth() -> Vector3:
	return _bone("crater") + _boss.global_transform.basis * Vector3(0, 1.0, 0.85)


## A flat disc on the ground, or over it, drawn by one of the shaders above.
func _disc(at: Vector3, radius: float, material: ShaderMaterial, unit := false) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2.0 if unit else radius * 2.0)
	var disc := MeshInstance3D.new()
	disc.mesh = plane
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(disc)
	disc.position = at
	if unit:
		disc.scale = Vector3(radius, 1.0, radius)
	return disc


func _shock(at: Vector3, radius: float, seconds: float, facing := Vector3.UP, red := false) -> void:
	var material := _shaded(SHOCK)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"run", 0.0)
	if red:
		material.set_shader_parameter(&"deep", Vector3(0.7, 0.0, 0.02))
		material.set_shader_parameter(&"bright", Vector3(1.0, 0.22, 0.16))
	var disc := _disc(at, radius, material, true)
	disc.basis = Basis(Quaternion(Vector3.UP, facing.normalized())) * disc.basis
	var run := disc.create_tween()
	run.tween_property(material, "shader_parameter/run", 1.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	run.tween_callback(disc.queue_free)


## A patch of its fire left on the ground.
func _burn_ground(at: Vector3, radius: float, seconds: float) -> void:
	var material := _shaded(BURNT_GROUND)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"radius", radius * 1.2)
	material.set_shader_parameter(&"fade", 0.0)
	var patch := _disc(at * Vector3(1, 0, 1) + Vector3.UP * randf_range(0.055, 0.075), radius * 1.2, material)
	var sparks := Fx.rising(radius * 0.6, 7, Color(0.95, 0.13, 0.03), 0.9, 0.12)
	patch.add_child(sparks)
	var burn := patch.create_tween()
	burn.tween_property(material, "shader_parameter/fade", 1.0, 0.14)
	burn.tween_interval(maxf(0.0, seconds - 0.7))
	burn.tween_property(material, "shader_parameter/fade", 0.0, 0.55)
	burn.tween_callback(patch.queue_free)


## The ground opening under it: cracks spread from its feet until `till`, still dim.
func _open_pit(at: Vector3, radius: float, till: float) -> ShaderMaterial:
	var material := _shaded(PIT)
	material.set_shader_parameter(&"radius", radius)
	material.set_shader_parameter(&"spread", 0.0)
	material.set_shader_parameter(&"heat", 0.15)
	material.set_shader_parameter(&"fade", 1.0)
	_disc(at + Vector3.UP * 0.05, radius * 1.05, material)
	_stage.create_tween().tween_property(material, "shader_parameter/spread", 1.0, till - _time).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	return material


## The pit flares and a storm of fire turns over the whole of it, thrown open from its feet; then it cools down.
func _eruption(at: Vector3, radius: float, seconds: float, pit: ShaderMaterial, hollow := false) -> void:
	pit.set_shader_parameter(&"heat", 1.6)
	_stage.create_tween().tween_property(pit, "shader_parameter/heat", 0.8, seconds)
	Fx.rocks(_stage, at, int(radius * 3.0), radius, 0.28, 0.0)
	_shock(at + Vector3.UP * 0.12, radius * 1.3, 0.6)
	var storm := _twister(at, [[radius * 0.9, radius * 1.0, 2.6 + radius * 0.2, 2.6], [radius * 0.66, radius * 0.86, 3.4 + radius * 0.25, 3.6],
		[radius * 0.36, radius * 0.62, 4.2 + radius * 0.3, 5.0]], radius * 0.85)
	var shells := storm.find_children("*", "MeshInstance3D", false, false)
	for shell: MeshInstance3D in shells:
		(shell.mesh as CylinderMesh).radial_segments = 64
	if hollow:  # leaves its burning wings in sight
		shells[1].queue_free()
		shells[2].queue_free()
	if not await _until(_time + seconds):
		return
	_end_twister(storm)
	var cool := _stage.create_tween()
	cool.tween_property(pit, "shader_parameter/heat", 0.0, 0.5)
	cool.parallel().tween_property(pit, "shader_parameter/fade", 0.0, 0.9)


## Lays a skin over rows of points, each row as long as the first. UV.x runs along a row up to `wide`, UV.y over the
## rows.
func _skin(mesh: ImmediateMesh, rows: Array[PackedVector3Array], wide: float, material: Material) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var across := rows[0].size()
	for i in rows.size() - 1:
		for j in across - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var r := i + corner.x
				var c := j + corner.y
				var along := rows[mini(r + 1, rows.size() - 1)][c] - rows[maxi(r - 1, 0)][c]
				var over := rows[r][mini(c + 1, across - 1)] - rows[r][maxi(c - 1, 0)]
				var normal := over.cross(along)
				mesh.surface_set_normal(normal.normalized() if normal.length_squared() > 1e-9 else Vector3.UP)
				mesh.surface_set_uv(Vector2(wide * c / (across - 1), float(r) / (rows.size() - 1)))
				mesh.surface_add_vertex(rows[r][c])
	mesh.surface_end()


func _skin_node() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = ImmediateMesh.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(node)
	return node


## A bullet of clear fire round the whole of it as it dives. The front of it is held to the body; behind the body it
## is a rope of its own that is dragged along, keeps a little of its swing and stretches with the speed, so it bends
## through every turn a moment after the dragon. Nothing hurts it meanwhile.
func _fireball(from: float, till: float) -> void:
	if not await _until(from):
		return
	var knots := 26
	var held := 13
	var step := 0.52
	var points := PackedVector3Array()
	var before := PackedVector3Array()
	var across := Vector3(cos(_boss.rotation.y), 0, -sin(_boss.rotation.y))
	var shell := _skin_node()
	var material := _shaded(COMET)
	material.set_shader_parameter(&"fade", 0.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.1)
	light.light_energy = 3.0
	light.omni_range = 11.0
	_stage.add_child(light)
	var dying := till + 0.26
	while _time < dying:
		var delta := clampf(get_process_delta_time(), 0.001, 0.033)
		# Straight down its length, whatever the neck and the tail do inside.
		var ahead := (_bone("head") - _bone("hips")).normalized()
		var nose_at := _bone("head") + ahead * 2.0
		var length := nose_at.distance_to(_bone("hips")) + 1.6
		if points.is_empty():
			for i in knots:
				points.append(nose_at - ahead * length * i / held)
			before = points.duplicate()
		for i in knots:
			if i < held:
				before[i] = points[i]
				points[i] = nose_at - ahead * length * i / held
				continue
			var swing := (points[i] - before[i]) * pow(0.004, delta)
			before[i] = points[i]
			points[i] += swing + Vector3.UP * 5.0 * delta * delta
		for pass_ in 4:
			for i in range(held, knots):
				# Bends a little at each knot, never in one place.
				var straight := (points[i - 1] - points[i - 2]).normalized()
				var way := points[i] - points[i - 1]
				way = way.lerp(straight * maxf(way.length(), step), 0.45)
				points[i] = points[i - 1] + way
				var far := way.length()
				if far > step * 1.35:
					points[i] = points[i - 1] + way / far * step * 1.35
				elif far < step * 0.35:
					points[i] = points[i - 1] + (way / far if far > 0.001 else Vector3.UP) * step * 0.35
		var alive := clampf((_time - from) / 0.16, 0.0, 1.0) * clampf((dying - _time) / 0.26, 0.0, 1.0)
		var rows: Array[PackedVector3Array] = []
		var side := across
		for i in knots:
			var share := float(i) / (knots - 1)
			var along := points[mini(i + 1, knots - 1)] - points[maxi(i - 1, 0)]
			along = along.normalized() if along.length_squared() > 1e-6 else Vector3.BACK
			# Carried on from the ring in front, so the skin does not wring itself where the body stands upright.
			side = (side - along * side.dot(along)).normalized()
			var top := side.cross(along)
			# A bullet: a rounded point, then straight sides, closing a little where it tears into flames.
			var nose := clampf(share / 0.4, 0.0, 1.0)
			var wide := 2.1 * pow(nose * (2.0 - nose), 0.8) * lerpf(1.0, 0.7, smoothstep(0.5, 1.0, share)) * lerpf(0.6, 1.0, alive)
			var row := PackedVector3Array()
			for j in 33:
				var angle := TAU * j / 32.0
				row.append(points[i] + (side * cos(angle) + top * sin(angle)) * wide)
			rows.append(row)
		_skin(shell.mesh, rows, 1.0, material)
		material.set_shader_parameter(&"fade", alive)
		light.position = points[5]
		light.light_energy = 3.0 * alive
		if not await _until(_time + 0.001):
			return
	shell.queue_free()
	light.queue_free()


## Wings of fire over what is left of its own: far larger, clear enough to see through, thrown open from the stumps
## and beating slowly, between two moments.
func _fire_wings(from: float, till: float, size := 1.6) -> void:
	if not await _until(from):
		return
	var unit := _on_bone("hips", Vector3.RIGHT).distance_to(_on_bone("hips", Vector3.ZERO))
	var wings: Array[MeshInstance3D] = [_skin_node(), _skin_node()]
	var material := _shaded(FIRE_WING)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.4, 0.1)
	light.omni_range = 10.0
	_stage.add_child(light)
	while _time < till + 0.5:
		var open := smoothstep(0.0, 0.55, _time - from)
		var alive := clampf((_time - from) / 0.2, 0.0, 1.0) * clampf((till + 0.5 - _time) / 0.5, 0.0, 1.0)
		material.set_shader_parameter(&"fade", alive)
		var facing := Basis(Vector3.UP, _boss.rotation.y)
		for w in 2:
			var side := "L" if w == 0 else "R"
			var flip := Vector3(1.0 if w == 0 else -1.0, 1, 1)
			var beat := sin(_time * 3.4) * 0.13
			var ways: Array[Vector3] = []
			for k in 6:
				var wide: Vector3 = WING_WAYS[k]
				# Shut, everything trails straight back; it opens outward and up from there.
				var way := Vector3(0.12, 0.3, -0.95).slerp(wide.normalized(), clampf(open * 1.15 - (0.0 if k < 2 else 0.1), 0.0, 1.0))
				way = way.rotated(Vector3.BACK, beat * (0.6 if k < 2 else 1.0))
				ways.append(facing * (way * flip) * WING_LENGTHS[k] * unit * size * lerpf(0.55, 1.0, open))
			var shoulder := _on_bone("wingarm_" + side, Vector3.ZERO)
			var elbow := shoulder + ways[0]
			var wrist := elbow + ways[1]
			var tips: Array[Vector3] = [wrist + ways[2], wrist + ways[3], wrist + ways[4], wrist + ways[5],
				_on_bone("hips", Vector3(0, 20, 0)) + facing * Vector3(0, 0, -0.6)]
			var rows: Array[PackedVector3Array] = []
			for r in 11:
				var row := PackedVector3Array()
				for c in 33:
					var over := c / 8.0
					var k := mini(int(over), 3)
					var part := over - k
					var base := wrist
					if k == 3:
						base = wrist.lerp(elbow, part * 2.0) if part < 0.5 else elbow.lerp(shoulder, part * 2.0 - 1.0)
					var edge := tips[k].lerp(tips[k + 1], part)
					edge = edge.lerp(base, 0.2 * sin(part * PI))
					# The flames reach past the wing's own edge.
					row.append(base.lerp(edge, 1.35 * r / 10.0))
				rows.append(row)
			_skin(wings[w].mesh, rows, 4.0, material)
		light.position = _bone("chest") + Vector3.UP * 2.5
		light.light_energy = 5.0 * alive
		if not await _until(_time + 0.001):
			return
	for wing in wings:
		wing.queue_free()
	light.queue_free()


## Fire poured from its mouth between two moments, wherever its head points, onto the ground `reach` off.
func _breathe(from: float, till: float, reach: float) -> void:
	if not await _until(from):
		return
	var jet := _licks(260, 0.55, Vector2(2.1, 2.1), 0.16, 1.0, 1.1, false)
	jet.spread = 8.0
	jet.initial_velocity_min = reach / 0.5
	jet.initial_velocity_max = reach / 0.42
	var widen := Curve.new()
	widen.add_point(Vector2(0.0, 0.25))
	widen.add_point(Vector2(1.0, 1.3))
	jet.scale_amount_curve = widen
	jet.position = _on_bone("head", MOUTH)
	jet.direction = Vector3(sin(_head_way()), -0.25, cos(_head_way())).normalized()
	_stage.add_child(jet)
	_glows.append([jet, "head", MOUTH])
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 4.0
	light.omni_range = 9.0
	_stage.add_child(light)
	var burnt := 0.0
	while _time < till:
		var way := _head_way()
		var struck := _boss.position + Vector3(sin(way), 0, cos(way)) * reach
		var mouth := _on_bone("head", MOUTH)
		jet.direction = (struck + Vector3.UP * 0.4 - mouth).normalized()
		light.position = mouth.lerp(struck, 0.6) + Vector3.UP
		if _time > burnt:
			burnt = _time + 0.09
			_burn_ground(_boss.position + Vector3(sin(way), 0, cos(way)) * reach * randf_range(0.45, 1.0), 1.1, 1.3)
		if not await _until(_time + 0.001):
			return
	jet.emitting = false
	light.create_tween().tween_property(light, "light_energy", 0.0, 0.3)


## The way its head points over the ground.
func _head_way() -> float:
	var ahead := (_bones.global_transform.basis * _bones.get_bone_global_pose(_bones.find_bone("head")).basis).z
	return atan2(ahead.x, ahead.z)


## The red light gathering in its mouth before a shot.
func _gather_beam(till: float) -> void:
	var ball := _ball(Vector3.ZERO, 0.3, _shaded(BEAM))
	(ball.material_override as ShaderMaterial).set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	_glows.append([ball, "head", MOUTH])
	ball.scale = Vector3.ONE * 0.05
	ball.create_tween().tween_property(ball, "scale", Vector3.ONE, till - _time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _until(till + 0.05):
		return
	ball.create_tween().tween_property(ball, "scale", Vector3.ONE * 0.02, 0.15)


## A rod between two spots, in the beam's own look.
func _rod(from: Vector3, to: Vector3, rod: MeshInstance3D) -> void:
	var way := to - from
	rod.position = (from + to) * 0.5
	rod.basis = Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1))


func _make_rod(radius: float, material: Material) -> MeshInstance3D:
	var rod := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	rod.mesh = tube
	material.render_priority = -1  # before the rings round it and the marks on the ground
	rod.material_override = material
	_stage.add_child(rod)
	return rod


## Makes a beam burn hotter and light the air round it.
func _stoke(material: ShaderMaterial, reach: float, grow: float) -> void:
	var glow := _shaded(BEAM_GLOW)
	glow.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	glow.set_shader_parameter(&"fade", 1.0)
	glow.set_shader_parameter(&"reach", reach)
	glow.set_shader_parameter(&"grow", grow)
	material.set_shader_parameter(&"hot", 1.0)
	glow.render_priority = -1
	material.next_pass = glow


## One shot of the beam, straight at the hero. A thin line follows them from `from`; at `lock` it stays where it
## is, and at `fire` the beam goes down it, through them if they are still there. It never bends after them.
## might: 0 from the sky, 1 aimed from the ground, 2 all it has, with red circles hung down the beam's way.
func _snipe(from: float, lock: float, fire: float, girth: float, harm: int, note: String, might := 0) -> void:
	if not await _until(from):
		return
	var sight := _flat(BLOOD)
	sight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sight.albedo_color = Color(0.75, 0.02, 0.03, 0.4)
	var line := _make_rod(0.03, sight)
	_gather_beam(fire)
	var chest := _hero.position + Vector3.UP * 0.9
	var locked := false
	var struck := Vector3.ZERO
	var halos: Array[MeshInstance3D] = []
	if might == 2:
		for i in 8:
			halos.append(_halo(i))
	while _time < fire:
		if _time < lock:
			chest = _hero.position + Vector3.UP * 0.9
			var way := chest - _boss.position
			_boss.rotation.y = lerp_angle(_boss.rotation.y, atan2(way.x, way.z), 1.0 - exp(-9.0 * get_process_delta_time()))
		elif not locked:
			locked = true
			struck = _down_line(chest)  # and there it lands, however its head jerks
			sight.albedo_color = Color(1.0, 0.04, 0.04, 0.95)
			(line.mesh as CylinderMesh).top_radius = 0.06
			(line.mesh as CylinderMesh).bottom_radius = 0.06
			_warn_ring(struck, 1.0, fire - lock)
		if not locked:
			struck = _down_line(chest)
		var muzzle := _on_bone("head", MOUTH)
		_rod(muzzle, struck, line)
		_hang_halos(halos, Geometry3D.get_closest_point_to_segment(chest, muzzle, struck), (_time - from) / (lock - from))
		if not await _until(_time + 0.001):
			return
	line.queue_free()
	var mouth := _on_bone("head", MOUTH)
	var material := _shaded(BEAM)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"fade", 1.0)
	material.set_shader_parameter(&"reach", mouth.distance_to(struck))
	if might > 0:
		_stoke(material, mouth.distance_to(struck), girth * 1.3)
	var rod := _make_rod(girth, material)
	_rod(mouth, struck, rod)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.08, 0.06)
	light.light_energy = 6.0
	light.omni_range = 7.0
	light.position = struck + Vector3.UP * 0.8
	_stage.add_child(light)
	Fx.flash(_stage, mouth, BLOOD, [2.6, 4.5, 8.0][might])
	_shock(struck + Vector3.UP * 0.1, [2.2, 3.6, 8.0][might], [0.35, 0.45, 0.8][might], Vector3.UP, true)
	_cut(struck, [0.9, 1.5, 3.2][might])
	if might > 0:
		_recoil((struck - mouth).normalized(), might)
	for i in halos.size():
		_burst_halo(halos[i], i * 0.025)
	var body := _hero.position + Vector3.UP * 0.9
	if Geometry3D.get_closest_point_to_segment(body, mouth, struck).distance_to(body) < girth + 0.55:
		_hurt(harm, note)
		var away := Vector3(struck.x - mouth.x, 0, struck.z - mouth.z).normalized()
		_lob_hero(_hero.position + away * 2.0, 0.4, 0.9)
	# It holds for a blink, its foot on the same spot, while the kick throws the head back.
	var hold: float = [0.16, 0.24, 0.65][might]
	while _time < fire + hold:
		if might == 2:
			# It swells and trembles for as long as it pours.
			var full := girth * (1.0 + 0.12 * sin(_time * 70.0))
			(rod.mesh as CylinderMesh).top_radius = full
			(rod.mesh as CylinderMesh).bottom_radius = full * 0.7
			_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.16
		_rod(_on_bone("head", MOUTH), struck, rod)
		if not await _until(_time + 0.001):
			return
	var dying := rod.create_tween().set_parallel()
	dying.tween_property(material, "shader_parameter/fade", 0.0, 0.14)
	if material.next_pass != null:
		dying.tween_property(material.next_pass, "shader_parameter/fade", 0.0, 0.14)
	dying.tween_property(light, "light_energy", 0.0, 0.25)
	dying.chain().tween_callback(rod.queue_free)


## What the shot does behind its mouth: red fire thrown back round its head and neck, rings of pressure across the
## beam's way, dust from its feet as they are driven back.
func _recoil(way: Vector3, might: int) -> void:
	var mouth := _on_bone("head", MOUTH)
	var strong := 1.0 if might == 1 else 1.9
	for i in 3:
		_shock(mouth - way * (0.2 + i * 0.75) * strong, (2.0 + i * 0.7) * strong, 0.32 + i * 0.09, way, true)
	for shell in 2:
		var side := CylinderMesh.new()
		side.bottom_radius = (0.35 + shell * 0.2) * strong
		side.top_radius = (1.5 + shell * 0.6) * strong
		side.height = (3.0 + shell * 0.6) * strong
		side.radial_segments = 32
		side.rings = 12
		side.cap_top = false
		side.cap_bottom = false
		var material := _shaded(TWISTER)
		material.set_shader_parameter(&"spin", 9.0 - shell * 3.0)
		material.set_shader_parameter(&"fade", 1.3)
		material.set_shader_parameter(&"deep", Vector3(0.55, 0.0, 0.015))
		material.set_shader_parameter(&"bright", Vector3(1.0, 0.2, 0.1))
		var cone := MeshInstance3D.new()
		cone.mesh = side
		cone.material_override = material
		_stage.add_child(cone)
		var turned := Basis(Quaternion(Vector3.UP, -way))
		cone.basis = turned * Basis.from_scale(Vector3(0.4, 0.1, 0.4))
		cone.position = mouth
		var blow := cone.create_tween()
		blow.tween_method(func(u: float) -> void:
			cone.basis = turned * Basis.from_scale(Vector3(lerpf(0.4, 1.0, u), lerpf(0.1, 1.0, u), lerpf(0.4, 1.0, u)))
			cone.position = mouth - way * side.height * 0.5 * lerpf(0.1, 1.0, u), 0.0, 1.0, 0.16).set_ease(Tween.EASE_OUT)
		blow.tween_property(material, "shader_parameter/fade", 0.0, 0.22 + 0.2 * (might - 1))
		blow.tween_callback(cone.queue_free)
	_shock(_boss.position + Vector3.UP * 0.12, 4.5 * strong, 0.5)
	for bone: String in ["hand_L", "hand_R", "foot_L", "foot_R"]:
		Fx.dust(_stage, _bone(bone) * Vector3(1, 0, 1), 0.8 * strong, 6)
	_camera.position += way * 0.8 * strong
	var flat := Vector3(way.x, 0, way.z).normalized()
	var shove := _stage.create_tween()
	shove.tween_property(_boss, "position", _boss.position - flat * 0.55 * strong, 0.14).set_ease(Tween.EASE_OUT)
	shove.tween_property(_boss, "position", _boss.position, 0.9).set_delay(0.5).set_trans(Tween.TRANS_SINE)


func _halo(index: int) -> MeshInstance3D:
	var material := _shaded(HALO)
	material.set_shader_parameter(&"seen", 0.0)
	material.set_shader_parameter(&"flare", 0.0)
	material.set_shader_parameter(&"turn", 1.0 + index * 0.35 if index % 2 == 0 else -1.0 - index * 0.35)
	return _disc(Vector3.ZERO, 1.0, material, true)


## Hangs the circles across the line from its mouth to the hero, large at the mouth and small at the hero. They light
## one after another, each closing in to its size.
func _hang_halos(halos: Array[MeshInstance3D], chest: Vector3, gone: float) -> void:
	var mouth := _on_bone("head", MOUTH)
	var way := (chest - mouth).normalized()
	for i in halos.size():
		var share := float(i) / (halos.size() - 1)
		var lit := clampf(gone * 1.15 * halos.size() - i, 0.0, 1.0)
		var wide := lerpf(2.9, 0.6, pow(share, 0.8)) * lerpf(1.7, 1.0, smoothstep(0.0, 1.0, lit))
		halos[i].position = mouth.lerp(chest, lerpf(0.06, 1.0, share))
		halos[i].basis = Basis(Quaternion(Vector3.UP, way)) * Basis.from_scale(Vector3(wide, 1.0, wide))
		(halos[i].material_override as ShaderMaterial).set_shader_parameter(&"seen", lit)


func _burst_halo(halo: MeshInstance3D, delay: float) -> void:
	var material := halo.material_override as ShaderMaterial
	material.set_shader_parameter(&"flare", 1.0)
	var burst := halo.create_tween().set_parallel()
	burst.tween_property(halo, "scale", halo.scale * Vector3(1.7, 1.0, 1.7), 0.5).set_delay(delay + 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	burst.tween_property(material, "shader_parameter/seen", 0.0, 0.45).set_delay(delay + 0.2)
	burst.chain().tween_callback(halo.queue_free)


## Where the line from its mouth through a spot comes to the ground.
func _down_line(through: Vector3) -> Vector3:
	var mouth := _on_bone("head", MOUTH)
	var way := through - mouth
	return mouth + way * minf(mouth.y / maxf(-way.y, 0.01), 3.0)


## The spot the beam struck: a burst, and a hole burnt into the ground.
func _cut(at: Vector3, radius := 0.9) -> void:
	Fx.embers(_stage, at + Vector3.UP * 0.2, int(10 * radius), 5.0 + radius * 2.0, BLOOD, 0.45)
	Fx.blast(_stage, at, radius)
	var hole := _open_pit(at, radius * 1.25, _time + 0.12)
	hole.set_shader_parameter(&"heat", 1.4)
	if not await _until(_time + 0.9):
		return
	var cool := _stage.create_tween()
	cool.tween_property(hole, "shader_parameter/heat", 0.0, 0.6)
	cool.parallel().tween_property(hole, "shader_parameter/fade", 0.0, 1.0)


## The beam held in its mouth and swept wherever the head turns, low over the ground and far out. It burns the ground
## where it ends and hits whoever it passes over, unless they roll through it.
func _rake(from: float, till: float, reach: float, harm: int, note: String) -> void:
	_gather_beam(from)
	if not await _until(from):
		return
	var material := _shaded(BEAM)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"fade", 1.0)
	material.set_shader_parameter(&"reach", reach)
	_stoke(material, reach, 0.5)
	var rod := _make_rod(0.36, material)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.08, 0.06)
	light.light_energy = 6.0
	light.omni_range = 8.0
	_stage.add_child(light)
	Fx.flash(_stage, _on_bone("head", MOUTH), BLOOD, 4.5)
	var scarred := Vector3.INF
	var pulse := from
	var hurt_at := -9.0
	while _time < till:
		var way := _head_way()
		var struck := _boss.position + Vector3(sin(way), 0, cos(way)) * reach
		var mouth := _on_bone("head", MOUTH)
		_rod(mouth, struck, rod)
		light.position = struck + Vector3.UP * 0.8
		if scarred.distance_to(struck) > 0.85:
			scarred = struck
			_burn_ground(struck, 1.0, 2.2)
			Fx.embers(_stage, struck + Vector3.UP * 0.2, 6, 6.0, BLOOD, 0.45)
		if _time > pulse:
			pulse = _time + 0.28
			_shock(mouth, 1.7, 0.3, struck - mouth, true)
		var body := _hero.position + Vector3.UP * 0.9
		if _time > _roll_till and _time > hurt_at + 1.5 and Geometry3D.get_closest_point_to_segment(body, mouth, struck).distance_to(body) < 0.8:
			hurt_at = _time
			_hurt(harm, note)
			_lob_hero(_hero.position + Vector3(sin(way), 0, cos(way)) * 1.6, 0.45, 1.0)
		if not await _until(_time + 0.001):
			return
	var dying := rod.create_tween().set_parallel()
	dying.tween_property(material, "shader_parameter/fade", 0.0, 0.2)
	dying.tween_property(material.next_pass, "shader_parameter/fade", 0.0, 0.2)
	dying.tween_property(light, "light_energy", 0.0, 0.3)
	dying.chain().tween_callback(rod.queue_free)


## The commander takes so many percent of its health; why is for the bench alone.
func _hurt(_percent: int, _why: String) -> void:
	pass


func _lob_hero(_to: Vector3, _seconds: float, _height: float) -> void:
	pass
