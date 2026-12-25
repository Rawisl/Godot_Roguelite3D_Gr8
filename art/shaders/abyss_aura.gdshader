shader_type spatial;
// Power that clings to armour and steel: a shell a hair over the part, dark but for bright cracks that crawl over it and
// a burning rim. Worn by the duelist's armour while it guards and by a blade that is about to cut.
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
// Metres it stands off the part, cracks a metre, how wide they are and how fast they crawl.
uniform float stand_off = 0.03;
uniform float cracks = 2.6;
uniform float crack_width : hint_range(0.01, 0.4) = 0.1;
uniform float crawl = 0.7;
uniform float rim_strength : hint_range(0.0, 4.0) = 1.3;
uniform float vein_strength : hint_range(0.0, 4.0) = 1.4;
// Set by the script.
uniform float power = 1.0;
uniform float clock = 0.0;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = abs(NORMAL);
	VERTEX += NORMAL * stand_off;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// Laid on from the side the face looks to.
	vec2 p = facing.y > max(facing.x, facing.z) ? at.xz : (facing.x > facing.z ? at.zy : at.xy);
	p *= cracks;
	float ridge = abs(noise(p + vec2(0.0, clock * crawl * 0.3)) - 0.5) + abs(noise(p * 2.1 + 5.0) - 0.5) * 0.35;
	float vein = 1.0 - smoothstep(crack_width * 0.4, crack_width, ridge);
	// Light runs along them in waves.
	float wave = 0.45 + 0.55 * sin(at.y * 4.0 - clock * crawl * 9.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 color = glow_color.rgb * rim * rim_strength;
	color += mix(glow_color.rgb * 1.4, core_color.rgb, wave * wave) * vein * vein_strength * (0.5 + 0.5 * wave);
	ALBEDO = color * power;
}
