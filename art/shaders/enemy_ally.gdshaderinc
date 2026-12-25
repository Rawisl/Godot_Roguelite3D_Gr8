// The look of a unit that fights for the commander (HeroAlly): a black green that covers most of its colours, and a bright
// green light along its outline, so nobody takes it for an enemy. The toon shaders lay it on in the unit's own draw
// (toon_family.gdshaderinc); a unit with another material gets it drawn over it (enemy_ally.gdshader).
uniform vec4 ally_ink : source_color = vec4(0.01, 0.06, 0.028, 1.0);
uniform vec4 ally_light : source_color = vec4(0.22, 0.95, 0.36, 1.0);
const float ALLY_COVER = 0.84;
const float ALLY_RIM_POWER = 2.4;
const float ALLY_RIM_GAIN = 1.3;

// rgb the light it gives off, a how much of what lies under it it hides.
vec4 ally_look(vec3 normal, vec3 view) {
	float facing = clamp(dot(normalize(normal), normalize(view)), 0.0, 1.0);
	float rim = pow(1.0 - facing, ALLY_RIM_POWER);
	// A little light on what faces the camera keeps the shape of the body readable under the cover.
	return vec4(ally_ink.rgb * mix(0.55, 1.5, facing) * ALLY_COVER + ally_light.rgb * rim * ALLY_RIM_GAIN,
			clamp(ALLY_COVER + rim * 0.3, 0.0, 1.0));
}
