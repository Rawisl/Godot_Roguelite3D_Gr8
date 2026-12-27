shader_type spatial;
// Cut crystal of the passive cards: the ice shards round the commander, the three magic swords and the ghost swords stuck in an
// enemy. Every face catches the light flat, seams run inside it (`seam`: which pattern of passive_matter), a glint runs along it
// and its rim is the brightest part. `dissolve` breaks it up from its tip with a burning edge.
render_mode unshaded, blend_mix, cull_back, shadows_disabled;

uniform vec4 deep_color : source_color = vec4(0.1, 0.3, 0.7, 1.0);
uniform vec4 body_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.9, 0.98, 1.0, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform vec3 seam = vec3(0.0, 1.0, 0.0);
uniform vec2 tile = vec2(1.0, 1.4);
uniform float flow = 0.1;
uniform float seam_light = 0.8;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float glint_speed = 0.45;
uniform float seed = 0.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

// Drawn from a PassiveBatch each piece adds its own: INSTANCE_CUSTOM x to dissolve, y to seed.
varying vec3 v_local;
varying vec2 v_own;

void vertex() {
	v_local = VERTEX;
	v_own = vec2(clamp(dissolve + INSTANCE_CUSTOM.x, 0.0, 1.0), seed + INSTANCE_CUSTOM.y);
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW) + 0.0001);
	float lit = 0.5 + 0.5 * dot(face, normalize(vec3(-0.45, 0.8, 0.4)));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	vec2 at = vec2(atan(v_local.x, v_local.z + 0.0001) / TAU * 2.0, v_local.y) * tile + vec2(v_own.y, -game_time * flow);
	float inside = dot(texture(matter, at).rgb, seam);
	float along = fract(v_local.y * 0.6 - game_time * glint_speed + v_own.y);
	float glint = exp(-pow((along - 0.5) / 0.035, 2.0)) * lit * flicker;
	vec3 color = mix(deep_color.rgb, body_color.rgb, lit * lit);
	color += body_color.rgb * inside * seam_light;
	color = mix(color, rim_color.rgb, clamp(rim * 0.85 + glint, 0.0, 1.0));
	float grain = texture(matter, v_local.xy * 1.7 + v_own.y).r * 0.7 + clamp(1.0 - v_local.y, 0.0, 1.0) * 0.3;
	float gone = grain - v_own.x * 1.05;
	if (gone < 0.0) {
		discard;
	}
	color = mix(rim_color.rgb, color, smoothstep(0.0, 0.09, gone + step(v_own.x, 0.001)));
	ALBEDO = color;
	ALPHA = clamp(opacity * (0.62 + 0.3 * lit + 0.5 * rim + 0.4 * inside), 0.0, 1.0);
}
