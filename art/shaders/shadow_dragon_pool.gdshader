shader_type spatial;
// Shadow lying on the ground, laid on a 1 x 1 quad scaled to the reach it stands for, or on a stack of them (UmbraShapes.shell),
// which gives it a depth: black that winds into its middle, fog that rolls over it and licks up along its edge, light caught
// in torn threads round it. A disc, or with a strip a band along Z; it can lag behind whoever it follows, and as a ring it
// is put together out of pieces.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.6, 0.25, 1.0, 0.9);
uniform vec4 fill_color : source_color = vec4(0.02, 0.012, 0.05, 0.9);
// The brightest threads of the rim.
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform float rim_width : hint_range(0.01, 0.5) = 0.12;
uniform float speed = 1.4;
// Turns the whirl makes from its edge to its middle, and how much light runs in it.
uniform float swirl : hint_range(0.0, 3.0) = 1.2;
uniform float vein_light : hint_range(0.0, 2.0) = 0.5;
// How far its outline goes in and out.
uniform float uneven : hint_range(0.0, 0.4) = 0.12;
// Metres the fog on it stands, and how much of it there is.
uniform float fog_height = 0.45;
uniform float fog : hint_range(0.0, 1.0) = 0.6;
// Half the quad over the reach it stands for: more than 1 leaves room to lag.
uniform float room : hint_range(1.0, 2.0) = 1.0;
// Pieces a ring is put together from, 0 for a whole one.
uniform float pieces = 0.0;
// Set per mesh: metres it reaches; length over width of a band, 0 for none; where it lags to, in shares of its reach; how much
// of the ring is there, 0 to 1; and how much of all of it.
uniform float metres = 2.5;
uniform float strip = 0.0;
uniform vec2 drag = vec2(0.0);
uniform float built : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying float layer;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	layer = UV2.x;
	VERTEX.y += layer * fog_height;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * room;
	float clock = TIME * speed;
	float r = length(p);
	float a = atan(p.y, p.x);
	float scale = clamp(metres * 0.16, 0.22, 1.1);
	float depth;
	float lump;
	float thread;
	float here = 1.0;
	if (strip > 0.0) {
		vec2 at = vec2(p.x, p.y * strip);
		lump = texture(smoke_tex, at * scale + vec2(clock * 0.02, clock * 0.06 + layer * 0.21)).r;
		// It still runs the way the body went.
		thread = texture(smoke_tex, vec2(at.x * 0.55 + lump * 0.1, at.y * 0.16 + clock * 0.09)).g;
		float edge = 0.92 + (texture(smoke_tex, vec2(at.y * 0.21, 0.3 + step(0.0, p.x) * 0.37) + clock * 0.015).r - 0.65) * uneven * 3.0;
		depth = min(edge - abs(p.x), (1.0 - abs(p.y)) * strip + (lump - 0.6) * 0.3);
	} else {
		vec2 way = r > 0.001 ? p / r : vec2(1.0, 0.0);
		// Wound in: the nearer the middle, the further it has turned.
		float wound = swirl * (1.0 - min(r, 1.0)) * 2.2 + clock * 0.16;
		mat2 turn = mat2(vec2(cos(wound), sin(wound)), vec2(-sin(wound), cos(wound)));
		vec2 q = turn * p;
		lump = texture(smoke_tex, q * scale + vec2(layer * 0.17, clock * 0.012)).r;
		float around = floor(3.0 + metres * 0.5);
		// Whole turns of the texture, and no mipmaps, so it closes on itself without a seam.
		thread = textureLod(smoke_tex, vec2((a + wound * 1.4) / 6.2831853 * around, r * 0.3 - clock * 0.05 + layer * 0.12), 0.0).g;
		float ragged = textureLod(smoke_tex, vec2(a / 6.2831853 * floor(around * 0.5), clock * 0.035), 0.0).r - 0.62;
		float behind = dot(way, drag);
		float edge = 0.92 + ragged * uneven * 2.0 + max(behind, 0.0) * (0.6 + 0.4 * behind) + min(behind, 0.0) * 0.25;
		depth = edge - r;
		if (pieces > 0.0) {
			float at = (a / 6.2831853 + 0.5) * pieces;
			float order = hash(floor(at) + 3.0) * 0.75;
			// Each piece grows from its middle until it meets the next, its ends torn.
			float grown = clamp((built - order) / 0.25, 0.0, 1.0);
			here = smoothstep(0.0, 0.12, grown * 1.12 - abs(fract(at) - 0.5) * 2.0 + (lump - 0.5) * 0.12 * step(grown, 0.99)) * step(0.001, grown);
		}
	}
	// Light in the threads along its edge: here bright, there gone.
	float near = exp(-pow((depth - rim_width * 0.35) / (rim_width * 0.6), 2.0));
	float rim = near * smoothstep(0.12, 0.75, thread * 0.75 + lump * 0.45) * here;
	if (layer < 0.01) {
		float body = smoothstep(0.0, 0.14, depth + (lump - 0.6) * uneven);
		float inner = smoothstep(0.05, 0.9, depth);
		vec3 color = fill_color.rgb + rim_color.rgb * pow(thread, 3.0) * vein_light * (1.0 - inner * 0.75);
		color = mix(color, rim_color.rgb, clamp(rim * 1.3, 0.0, 1.0));
		color = mix(color, core_color.rgb, smoothstep(0.7, 1.15, rim * 1.35) * core_color.a);
		ALBEDO = color;
		ALPHA = max(body * fill_color.a, rim * rim_color.a) * fade;
	} else {
		// The fog over it: less and less of it the higher it is, most of it along the edge, where it licks up.
		float edge_fog = near * here * 0.55;
		float cover = lump * 0.75 + thread * 0.35 + edge_fog - mix(0.62, 1.25, layer) - (1.0 - smoothstep(-0.02, 0.2, depth)) * 0.6;
		float body = smoothstep(0.0, 0.3, cover) * (fill_color.a > 0.01 ? 1.0 : smoothstep(0.05, 0.4, near));
		vec3 color = mix(fill_color.rgb + rim_color.rgb * 0.1, rim_color.rgb, clamp(near * 0.85 * thread + layer * 0.12, 0.0, 1.0));
		ALBEDO = color;
		ALPHA = body * fog * fade * (1.0 - layer * 0.5) * here;
	}
}
