shader_type spatial;
// The breath of the Black Dragon (DragonBreath): soft sheets of fire that leave its mouth, come down on the ground and
// roll over it to the end of the blow, wound round the way they go. One MultiMesh; each sheet runs the way over and over.
// INSTANCE_CUSTOM: x its place in the round, y what it is (0 dark at the rim, 0.5 the fire, 1 the heat inside), z its
// place round the stream, w its size.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/dragon_fire.gdshaderinc"

// Ways a second a sheet runs, and turns the stream makes round itself on the way.
uniform float pace = 2.1;
uniform float wound = 0.55;
// Share of the way at which it touches the ground.
uniform float touch : hint_range(0.05, 1.0) = 0.5;
// Set by the script, in metres of the ground it is laid over: ahead is +Z.
uniform vec3 mouth = vec3(0.0, 2.5, 4.0);
uniform float reach = 14.0;
uniform float half_width = 1.75;
uniform float throat = 0.3;
uniform float clock = 0.0;
// 0 to 1 as it runs out, and as it lets go of the mouth.
uniform float share = 1.0;
uniform float gone = 0.0;
// 1 for fire poured straight down that runs out over the ground on all sides, to reach.
uniform float radial = 0.0;

varying float kind;
varying float along;
varying float chance;
varying float shown;

vec3 way_at(float t, float turned) {
	if (radial > 0.5) {
		if (t < 0.3) {
			return mix(mouth, vec3(0.0, 0.6, 0.0), t / 0.3);
		}
		return vec3(sin(turned), 0.0, cos(turned)) * reach * (t - 0.3) / 0.7 + vec3(0.0, 0.6, 0.0);
	}
	float down = smoothstep(0.0, touch, t);
	return vec3(mouth.x * (1.0 - t), mix(mouth.y, 0.7, down), mix(mouth.z, reach, t));
}

void vertex() {
	kind = INSTANCE_CUSTOM.y;
	chance = INSTANCE_CUSTOM.x;
	float t = fract(clock * pace * mix(0.8, 1.2, fract(chance * 7.3)) + chance);
	along = t;
	shown = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.8, 1.0, t)) * step(t, share * 1.05) * smoothstep(gone * 1.2 - 0.25, gone * 1.2, t + 0.001);
	// The heat keeps to the middle, the dark to the rim.
	float out_by = kind > 0.75 ? 0.15 : (kind > 0.25 ? 0.5 : 0.85);
	float round_at = INSTANCE_CUSTOM.z * 6.2832 + t * wound * 6.2832;
	float wide = mix(throat, half_width, pow(t, 0.75));
	float turned = INSTANCE_CUSTOM.z * 6.2832 + chance * 9.0;
	vec3 middle = way_at(t, turned);
	vec3 tangent = normalize(way_at(min(t + 0.04, 1.0), turned) - way_at(max(t - 0.04, 0.0), turned));
	vec3 aside = vec3(1.0, 0.0, 0.0);
	if (radial > 0.5) {
		wide = mix(throat, 1.0, smoothstep(0.0, 0.3, t));
		aside = normalize(cross(vec3(0.0, 1.0, 0.0), tangent) + vec3(0.001, 0.0, 0.0));
	}
	vec3 over = normalize(cross(tangent, aside));
	float low = mix(1.0, 0.6, smoothstep(0.2, touch, t));
	vec3 at = middle + (aside * cos(round_at) - over * sin(round_at) * low) * wide * out_by;
	// It curls up off the ground the farther it has come.
	vec3 lean = normalize(tangent + (at - middle) / max(wide, 0.1) * 0.2 + vec3(0.0, 0.3 * t * t, 0.0));
	at.y = max(at.y, 0.35);
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 side = normalize(cross(lean, eye - at) + vec3(0.0001));
	float size = INSTANCE_CUSTOM.w * mix(0.3, 1.0, smoothstep(0.0, 0.35, t));
	float tall = size * mix(1.8, 4.4, t);
	float girth = size * mix(1.0, 3.0, t) * mix(1.0, half_width / 1.75, 0.6) * (kind > 0.75 ? 0.7 : 1.0);
	VERTEX = at + side * (UV.x - 0.5) * girth + lean * (UV.y - 0.45) * tall;
}

void fragment() {
	float life = kind < 0.25 ? 0.45 + along * 0.5 : along * 0.75;
	vec4 fire = dragon_fire(vec2(UV.x * 2.0 - 1.0, UV.y), life, step(0.75, kind), chance, clock * 1.3);
	// Out at the rim it is smoke more than fire.
	fire.rgb *= kind < 0.25 ? 0.6 : 1.2;
	fire.a = kind < 0.25 ? min(fire.a * 1.5, 0.85) : fire.a;
	ALBEDO = fire.rgb * shown;
	ALPHA = fire.a * shown;
}
