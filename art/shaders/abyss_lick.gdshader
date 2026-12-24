shader_type spatial;
// Fire of the abyss as many solid tongues (AbyssFire, AbyssBladeFire, the ring of a duel), drawn as one MultiMesh. Each
// tongue shoots up, bends, is cut loose from below and starts again, out of step with the rest. White-hot at its root,
// red, black at its tip. INSTANCE_CUSTOM: x how hot it is, y its place along what burns, 0 to 1.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Rounds a second each tongue makes, how far it bends out and how much it whips from side to side, against its height.
uniform float pace = 1.7;
uniform float bend = 0.28;
uniform float whip = 0.1;
// Where white turns to red and red to black on a tongue.
uniform float white_to : hint_range(0.0, 1.0) = 0.16;
uniform float black_from : hint_range(0.0, 1.0) = 0.66;
// Set by the script: seconds, how strong it burns, and how far along it is alight.
uniform float clock = 0.0;
uniform float power = 1.0;
uniform float lit = 1.0;

varying float round_at;
varying float hot;
varying float up;
varying vec3 facet;

float hash(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void vertex() {
	float chance = hash(float(INSTANCE_ID) + 1.0);
	round_at = fract(clock * pace * mix(0.8, 1.25, chance) + chance * 7.0);
	hot = INSTANCE_CUSTOM.x;
	up = VERTEX.y;
	float grown = smoothstep(0.0, 0.35, round_at) * power * step(INSTANCE_CUSTOM.y, lit);
	// Thin again as it is cut loose.
	float girth = grown * (1.0 - smoothstep(0.55, 1.0, round_at));
	VERTEX.xz *= girth;
	VERTEX.y *= grown * mix(0.75, 1.15, round_at);
	// Bellied out low down, drawn in again at the point, and whipping from side to side more the higher up.
	VERTEX.z += (sin(up * 3.0) * bend - up * up * bend * 0.8) * grown;
	VERTEX.x += (sin(up * 5.0 - clock * 10.0 + chance * 6.3) * whip + sin(up * 9.0 - clock * 17.0 + chance * 20.0) * whip * 0.4) * up * grown;
	facet = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (up < smoothstep(0.5, 1.0, round_at) * 1.05 - 0.05) {
		discard;
	}
	float height = up + (1.0 - hot) * 0.18 + round_at * 0.2 - 0.02;
	// Hot along the spine of the leaf, cooler toward its edges: each tongue holds a smaller, brighter one.
	float spine = 1.0 - abs(UV.y - 0.5) * 2.0;
	height += 0.16 - spine * 0.4 * (1.0 - up * up);
	float lit_side = 0.9 + 0.1 * dot(normalize(facet), normalize(vec3(0.35, 0.8, 0.45)));
	vec3 red = glow_color.rgb * lit_side;
	vec3 color = mix(core_color.rgb, mix(min(glow_color.rgb * 1.4, vec3(1.0)), core_color.rgb, 0.3), smoothstep(white_to, white_to + 0.06, height));
	color = mix(color, red, smoothstep((white_to + black_from) * 0.5, (white_to + black_from) * 0.5 + 0.08, height));
	color = mix(color, mix(ink_color.rgb, red, 0.35), smoothstep(black_from, black_from + 0.1, height));
	ALBEDO = color;
}
