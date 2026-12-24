shader_type spatial;
// The thread that ties two places of shadow (UmbraThread), a ribbon turned to the camera: torn fibres that wander off the line
// between its ends and run from one to the other, white where they meet.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
// Metres it wanders to both sides.
uniform float wander = 0.55;
// Set by the script, in metres of the world.
uniform vec3 start = vec3(0.0);
uniform vec3 end = vec3(0.0, 0.0, 1.0);
uniform float width = 0.6;
uniform float flow = 0.0;
uniform float sag = 0.0;

varying float along;

void vertex() {
	float share = UV.x;
	vec3 way = end - start;
	float long = max(length(way), 0.01);
	along = share * long;
	vec3 at = mix(start, end, share);
	float held = sin(share * 3.14159);
	at.y -= held * sag;
	vec3 side = normalize(cross(way / long, normalize(CAMERA_POSITION_WORLD - at)) + vec3(0.0001));
	float off = textureLod(smoke_tex, vec2(along * 0.045 - flow * 0.012, 0.37), 0.0).r + 0.5 * textureLod(smoke_tex, vec2(along * 0.13 + flow * 0.02, 0.71), 0.0).r - 0.95;
	at += side * off * wander * 2.0 * held;
	// Wide at its ends, where it comes out of the shadow.
	VERTEX = at + side * (UV.y - 0.5) * width * 2.4 * mix(1.5, 0.8, held);
}

void fragment() {
	float off = abs(UV.y - 0.5) * 2.0;
	float fibre = texture(smoke_tex, vec2(UV.y * 0.55 + 0.2, along * 0.1 - flow * 0.09)).g;
	float lump = texture(smoke_tex, vec2(along * 0.16 - flow * 0.11, UV.y * 0.4)).r;
	float mass = 0.95 - off * 1.15 + (fibre - 0.5) * 0.9 + (lump - 0.6) * 0.6;
	vec3 color = mix(ink_color.rgb, glow_color.rgb * 1.4, smoothstep(0.1, 0.6, mass));
	ALBEDO = mix(color, core_color.rgb, smoothstep(0.75, 1.15, mass + fibre * 0.25));
	ALPHA = smoothstep(0.0, 0.4, mass) * smoothstep(0.0, 0.07, UV.x) * smoothstep(0.0, 0.07, 1.0 - UV.x);
}
