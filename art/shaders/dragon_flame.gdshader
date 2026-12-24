shader_type spatial;
// Flames that stand (DragonFlame, DragonBlaze) or hang on something that flies: soft sheets that turn round their own
// length to face the camera, so they are never seen from the side. INSTANCE_CUSTOM: x a number of its own, y how much
// orange it has, z its place in the round, w how fast it goes.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/dragon_fire.gdshaderinc"

// Set by the script: seconds, how high they stand, and 0 to 1 over the life of a burst (below 0 for one that burns on).
uniform float clock = 0.0;
uniform float power = 1.0;
uniform float share = -1.0;

varying float life;
varying float chance;
varying float heat;
varying float shown;

void vertex() {
	chance = INSTANCE_CUSTOM.x;
	heat = INSTANCE_CUSTOM.y;
	life = share >= 0.0 ? clamp(share * 1.25 - INSTANCE_CUSTOM.z * 0.25, 0.0, 1.0) : fract(clock * INSTANCE_CUSTOM.w + INSTANCE_CUSTOM.z);
	float grown = share >= 0.0 ? 1.0 - pow(1.0 - min(life * 4.0, 1.0), 3.0) : smoothstep(0.0, 0.3, life);
	shown = share >= 0.0 ? 1.0 : smoothstep(0.0, 0.2, life) * (1.0 - smoothstep(0.65, 1.0, life));
	mat4 stands = MODEL_MATRIX;
	vec3 root = stands[3].xyz;
	vec3 up = stands[1].xyz;
	float tall = length(up) * power * mix(0.35, 1.0, grown) * (1.0 + life * 0.25);
	up = normalize(up);
	vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - root) + vec3(0.0001));
	float wide = length(stands[0].xyz) * mix(0.7, 1.15, life) * min(power, 1.0);
	vec3 at = root + up * (UV.y * tall + life * tall * 0.12) + side * (UV.x - 0.5) * wide;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 fire = dragon_fire(vec2(UV.x * 2.0 - 1.0, UV.y), life, heat, chance, clock);
	ALBEDO = fire.rgb * shown;
	ALPHA = fire.a * shown;
}
