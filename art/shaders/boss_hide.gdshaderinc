// The close detail of a hide of the dark point demons. The texture painted for them (demon_flesh.png) goes over them in
// one great sheet of some twenty metres, so near by a boss was bare facets. This lays four greys (boss_hide.png) over the
// same UV many times as often. What a place is made of is read off its painted colour: bone and blades are pale, cloth,
// wings and gore red, all the rest skin.
// In fragment(): HideDetail hide = hide_at(UV, COLOR.rgb); then hide_normal(...), and hide.paint in place of the painted colour.

group_uniforms hide;
uniform sampler2D hide_map : hint_default_white, filter_linear_mipmap, repeat_enable;
// How many times as often as the great sheet each of them goes over the body.
uniform float plate_scale = 3.6;
uniform float crease_scale = 4.6;
// 0 all sinew and creases, 1 all plates of thick skin.
uniform float plate_share : hint_range(0.0, 1.0) = 0.4;
// How deep it is cut, how far its tones lie apart, and how much light it throws back.
uniform float hide_relief : hint_range(0.0, 3.0) = 1.0;
uniform float hide_contrast : hint_range(0.0, 2.0) = 1.2;
uniform float hide_shine : hint_range(0.0, 1.0) = 0.3;
// What a middling place of each is turned to, and how far. The painted light and shade stay.
uniform vec4 skin_color : source_color = vec4(0.23, 0.2, 0.28, 1.0);
uniform vec4 bone_color : source_color = vec4(0.66, 0.63, 0.7, 1.0);
uniform vec4 cloth_color : source_color = vec4(0.32, 0.12, 0.2, 1.0);
uniform float recolor : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

struct HideDetail {
	vec3 paint;
	float height;
	float shine;
	float rough;
	// For the light along the edge: uneven, as the hide is.
	float stain;
};

HideDetail hide_at(vec2 uv, vec3 color) {
	float pale = smoothstep(0.32, 0.5, color.g);
	float red = smoothstep(0.015, 0.06, color.r - max(color.g, color.b)) * (1.0 - pale);
	vec4 wide = texture(hide_map, uv * plate_scale);
	vec4 close = texture(hide_map, uv * crease_scale);
	float skin = mix(close.g, wide.b, plate_share) * 0.88 + texture(hide_map, uv * crease_scale * 1.9).a * 0.12;
	// Long soft streaks: worn bone and steel are smooth.
	float bone = wide.g;
	float cloth = close.g;
	HideDetail hide;
	hide.stain = wide.r;
	hide.height = mix(mix(skin, cloth * 0.45, red), bone * 0.2, pale);
	float tone = mix(mix(skin * 0.55 + wide.r * 0.37, cloth * 0.45 + wide.r * 0.47, red), bone * 0.42 + wide.r * 0.5, pale) + close.a * 0.08;
	float light = dot(color, vec3(0.3, 0.55, 0.15));
	vec3 turned = mix(mix(skin_color.rgb * light / 0.21, cloth_color.rgb * color.r / 0.32, red), bone_color.rgb * light / 0.64, pale);
	hide.paint = mix(color, turned, recolor) * (1.0 + (tone - 0.5) * mix(mix(1.35, 1.15, red), 0.85, pale) * hide_contrast);
	hide.shine = hide_shine * mix(mix(1.0, 0.25, red), 1.3, pale);
	hide.rough = mix(mix(0.85, 0.55, skin), 0.5, pale);
	return hide;
}

// The surface leans by how the height changes on the screen. across and down: dFdx and dFdy of VERTEX; rise: of the height.
vec3 hide_normal(vec3 normal, vec3 across, vec3 down, vec2 rise) {
	vec3 r1 = cross(down, normal);
	vec3 r2 = cross(normal, across);
	float area = dot(across, r1);
	vec3 slope = sign(area) * (rise.x * r1 + rise.y * r2);
	return normalize(abs(area) * normal - slope * 0.06 * hide_relief);
}
