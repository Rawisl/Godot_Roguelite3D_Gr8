shader_type spatial;
// The body of a whirlwind of the twin blades: broad ribbons that wind up round it, each a piece of its own
// (twin_tornado_mesh.gd). UV.x runs up along a ribbon, against the wind, so the turning wind seems to climb; UV.y runs
// across it from its lower to its upper edge; UV2.x is a number of its own, UV2.y 1 for the ribbon that is light all
// along; CUSTOM0.xy its length and its width in metres.
// The ribbons are solid, so they hide each other, and are torn open along their ends and edges, so one sees through
// between them. The light runs in streaks along them and in their upper rims, never as spots.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://art/shaders/twin_tornado.gdshaderinc"

// Turns a second.
uniform float spin = 1.7;

varying vec2 at;
varying flat vec4 own;
varying float height;
varying flat float now;
varying flat float grown;
varying flat float torn;
varying flat float flash;

void vertex() {
	at = UV;
	own = vec4(UV2, CUSTOM0.xy);
	height = VERTEX.y;
	now = own_clock(COLOR.a);
	grown = INSTANCE_CUSTOM.x;
	torn = COLOR.r;
	flash = COLOR.g;
	vec3 p = turned(VERTEX, 6.2831853 * now * spin * mix(0.85, 1.2, fract(UV2.x * 7.31)));
	p.xz += inverse(mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz)) * bent(p.y, INSTANCE_CUSTOM.zw, now);
	VERTEX = p;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 m = vec2(at.x * own.z, at.y * own.w);
	float streak = texture(noise_tex, vec2(m.x * 0.13 + now * 0.35 + own.x * 3.0, m.y * 0.9 + own.x)).r;
	float fine = texture(noise_tex, vec2(m.x * 0.3 + now * 0.7 + own.x, m.y * 2.6)).g;
	float lump = texture(noise_tex, vec2(m.x * 0.4 + own.x * 5.0, m.y * 1.3)).b;
	// Torn ends and edges.
	float ends = min(at.x, 1.0 - at.x) * own.z;
	float solid = ends * 1.1 + (streak - 0.5) * 0.5;
	float edge = min(at.y, 1.0 - at.y) * own.w;
	solid = min(solid, edge * 7.0 + (streak - 0.42) * 0.7 + 0.12);
	if (solid < 0.05 || lump * 0.6 + streak * 0.4 < torn * 1.1 || at.x > grown * 1.4) {
		discard;
	}
	float up = clamp(height / 2.7, 0.0, 1.0);
	float shade = smoothstep(0.25, 0.85, streak * 0.75 + at.y * 0.35);
	vec3 c = mix(hollow_color.rgb, body_color.rgb, shade);
	c = mix(c, light_color.rgb, smoothstep(0.62, 0.95, streak * 0.6 + fine * 0.5) * 0.75);
	// The upper rim, brighter on some lengths of the ribbon than on others, and a thin blue one below.
	float along = smoothstep(0.25, 0.75, texture(noise_tex, vec2(m.x * 0.09 + now * 0.2, own.x * 1.7)).r);
	float rim = smoothstep(0.17, 0.02, (1.0 - at.y) * own.w - (fine - 0.5) * 0.06) * mix(0.45, 1.0, along);
	c = mix(c, mix(light_color.rgb, rim_color.rgb, 0.35 + up * 0.65), rim);
	c = mix(c, white_color.rgb * 1.15, smoothstep(0.7, 1.0, rim) * smoothstep(0.5, 0.9, along) * 0.8);
	c = mix(c, mix(blue_color.rgb, light_color.rgb, 0.45), smoothstep(0.1, 0.02, at.y * own.w) * 0.55);
	// Inside it is dark.
	if (!FRONT_FACING) {
		c = mix(c, hollow_color.rgb, 0.55);
	}
	vec3 bright = mix(light_color.rgb, white_color.rgb * 1.2, smoothstep(0.2, 0.8, streak * 0.6 + (1.0 - abs(at.y - 0.5) * 2.0) * 0.5));
	c = mix(c, bright, own.y);
	// Lit from the light at its foot.
	c += light_color.rgb * 0.22 * (1.0 - smoothstep(0.0, 0.32, up));
	c = mix(c, white_color.rgb * 1.3, clamp(flash, 0.0, 1.0));
	ALBEDO = c * brightness;
}
