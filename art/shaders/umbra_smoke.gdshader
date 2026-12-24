shader_type spatial;
// Puffs of shadow (UmbraSmoke): quads turned to the camera, torn by a texture, dark inside with violet light caught in their
// thin edges. They thin out toward the ground instead of being cut by it.
// INSTANCE_CUSTOM: share of its life, seed, how hot it is, how thick.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.8;
// How much light its thin edges catch.
uniform float edge_light : hint_range(0.0, 2.0) = 0.8;
uniform float spin = 1.1;
// Metres over the ground it is all there by.
uniform float clear_ground = 0.55;

varying vec4 life;
varying float high;

void vertex() {
	life = INSTANCE_CUSTOM;
	vec3 middle = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float turned = life.y * 6.2831 + (life.y - 0.5) * spin * life.x * 4.0;
	vec2 at = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * (UV - 0.5);
	vec3 world = middle + INV_VIEW_MATRIX[0].xyz * at.x * size + INV_VIEW_MATRIX[1].xyz * at.y * size;
	high = world.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 shift = vec2(life.y * 7.3, life.y * 3.1);
	float slow = life.x * 0.22;
	float bend = texture(smoke_tex, UV * 0.45 + shift.yx + slow * 0.5).r - 0.5;
	float lump = texture(smoke_tex, UV * 0.55 + shift + bend * 0.16 + vec2(0.0, slow)).r;
	float thread = texture(smoke_tex, UV * vec2(0.9, 0.6) + shift.yx * 1.7 + bend * 0.3 - vec2(0.0, slow * 1.6)).g;
	float mass = (1.0 - r * r) * 1.15 + (lump - 0.5) * 1.1 + (thread - 0.5) * 0.35 - 0.25;
	// It is eaten away from its thin places inward.
	float gone = mix(0.0, 0.95, life.x * life.x);
	float left = mass - gone;
	float body = smoothstep(0.0, 0.42, left);
	float edge = body * (1.0 - smoothstep(0.12, 0.6, left));
	vec3 color = ink_color.rgb + glow_color.rgb * 0.22 * lump;
	color += glow_color.rgb * edge * edge_light * (0.4 + 0.9 * thread);
	float hot = life.z * (1.0 - life.x) * smoothstep(0.35, 1.0, left) * lump;
	color = mix(color, mix(glow_color.rgb * 1.4, core_color.rgb, hot), clamp(hot * 1.6, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = body * density * life.w * smoothstep(0.0, 0.12, life.x) * smoothstep(0.02, clear_ground, high);
}
