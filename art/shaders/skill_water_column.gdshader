shader_type spatial;
// A column of water that pours out of the sky: a solid body of blue water with white streaks racing down it, torn at
// its sides, and a crown of splashes round its foot. It is one tube (TorrentFx.column_shape): UV.x goes round it, UV.y
// runs down the water from the sky (0) to the ground (1), and from there out over the crown (2). The water comes down as
// reach goes 0 to 1 and runs dry from the top as drain does. Seen from outside only, so it lies once on the screen.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 deep_color : source_color = vec4(0.05, 0.27, 0.66, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.62, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
// Heights of the column the water falls in a second.
uniform float fall_speed = 1.5;
// How much the sides of the column bulge and pinch, and how far its foot flares, as shares of its radius.
uniform float bulge = 0.07;
uniform float foot_flare = 0.55;
uniform float opacity : hint_range(0.0, 1.0) = 0.94;
uniform float game_time = 0.0;
uniform float reach = 1.0;
uniform float drain = 0.0;
// 0 to 1: how far the crown of splashes has risen.
uniform float splash = 0.0;

varying float facing;

void vertex() {
	float v = min(UV.y, 1.0);
	float round_it = UV.x * 6.2831853;
	float width = 1.0 + bulge * (sin(v * 26.0 - game_time * 19.0 + round_it * 2.0) + 0.6 * sin(v * 47.0 - game_time * 31.0 - round_it * 3.0));
	width += foot_flare * pow(smoothstep(0.88, 1.0, v), 2.0) * splash;
	// The water comes down with a round head and runs out in a thinning tail.
	width *= sqrt(clamp((reach - v) * 9.0 + 0.12, 0.0, 1.0)) * sqrt(clamp((v - drain) * 9.0 + 0.05, 0.0, 1.0));
	if (UV.y > 1.0) {
		// The crown: thrown up and out in tongues that never stand still.
		float tongue = 0.75 + 0.35 * sin(round_it * 5.0 + game_time * 9.0) + 0.25 * sin(round_it * 9.0 - game_time * 13.0);
		width = mix(0.9, 1.0, splash);
		VERTEX.y *= splash * tongue;
	}
	VERTEX.xz *= width;
	facing = dot(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		facing = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).z / max(length(NORMAL), 0.001);
	}
}

void fragment() {
	float v = UV.y;
	float crown = step(1.0, v);
	if (crown < 0.5 && facing < 0.0) {
		discard;
	}
	float side = clamp(abs(facing), 0.0, 1.0);
	float fall = game_time * fall_speed;
	// The texture's streaks lie across it, so the way down is its x.
	float broad = texture(matter, vec2(v * 0.9 - fall, UV.x * 2.0)).b;
	float fine = texture(matter, vec2(v * 1.7 - fall * 1.7, UV.x * 5.0 + 0.3)).b;
	float clouds = texture(matter, vec2(UV.x * 3.0, v * 2.2 - fall * 2.0)).r;
	float streak = smoothstep(0.35, 0.95, broad * 0.6 + fine * 0.6);
	vec3 water = mix(deep_color.rgb, glow_color.rgb, clamp(side * 0.75 + clouds * 0.45 - 0.1, 0.0, 1.0));
	// White water: in the streaks, at the torn sides, at the head as it falls and where it breaks on the ground.
	float foam = streak * 0.75 + smoothstep(0.42, 0.08, side) * (0.35 + 0.5 * clouds);
	foam += smoothstep(0.1, 0.0, reach - v) * step(reach, 0.999) + smoothstep(0.86, 1.0, v) * (0.35 + clouds * 0.6);
	float cover = opacity * smoothstep(0.0, 0.3, side + clouds * 0.25);
	float torn = (clouds - 0.5) * 0.1;
	float shown = smoothstep(reach + 0.001, reach - 0.03, v + torn * step(reach, 0.999)) * smoothstep(drain - 0.001, drain + 0.05, v + torn + step(drain, 0.0));
	if (crown > 0.5) {
		float out_way = v - 1.0;
		foam = 0.55 + clouds * 0.6;
		// The edge of the crown is ragged and breaks into drops.
		cover = 0.8 * smoothstep(out_way - 0.12, out_way + 0.12, 0.25 + clouds * 0.75) * smoothstep(0.0, 0.25, splash) * (1.0 - out_way * 0.4);
		shown = 1.0;
	}
	float a = clamp(cover * shown, 0.0, 1.0);
	ALBEDO = mix(water, core_color.rgb, clamp(foam, 0.0, 1.0)) * a;
	ALPHA = a;
}
