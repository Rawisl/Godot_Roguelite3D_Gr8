shader_type spatial;
// Shock ring of the Hazard exit cinematic, on a flat plane over the island. A bright ring with a
// dark trough behind it runs out from the centre; `radius` is how far it has gone, in metres.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float radius = 0.0;
uniform float width = 1.6;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Half the plane's side, in metres, so UV maps to metres.
uniform float half_size = 30.0;

void fragment() {
	float d = length((UV - 0.5) * 2.0 * half_size);
	float x = (d - radius) / width;
	float crest = exp(-x * x * 4.0);
	float trough = exp(-(x + 1.2) * (x + 1.2) * 3.0) * step(d, radius);
	// Thin echo rings behind the main one.
	float echo = 0.35 * exp(-pow((d - radius * 0.7) / (width * 0.5), 2.0) * 4.0);
	vec3 col = vec3(1.0) * crest + vec3(0.0) * trough;
	ALBEDO = col;
	ALPHA = clamp(crest + trough * 0.8 + echo, 0.0, 1.0) * fade;
}
