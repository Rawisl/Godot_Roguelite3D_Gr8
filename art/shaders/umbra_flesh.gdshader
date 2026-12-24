shader_type spatial;
// Flesh made of shadow, the hands of the Shadow Dragon: near black, light in threads along its outline and in cracks that
// beat, its lower end lost in smoke.
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 body_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
uniform vec4 rim_color : source_color = vec4(0.6, 0.25, 1.0, 1.0);
uniform float rim_power : hint_range(0.5, 6.0) = 1.3;
uniform float vein_light : hint_range(0.0, 2.0) = 0.7;

varying vec3 local;
varying float high;

void vertex() {
	local = VERTEX;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 at = vec2(local.x + local.z, local.y);
	float lump = texture(smoke_tex, at * 0.7).r;
	float thread = texture(smoke_tex, at * vec2(0.9, 0.35) - vec2(0.0, TIME * 0.16)).g;
	float crack = texture(smoke_tex, at * 0.55 + 0.2).b;
	if (high < 0.35 * lump * 1.4 - 0.1) {
		discard;
	}
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), rim_power);
	float beat = 0.6 + 0.4 * sin(TIME * 7.0 + local.y * 4.0);
	vec3 color = body_color.rgb + rim_color.rgb * 0.07 * lump;
	color = mix(color, rim_color.rgb, clamp(rim * (0.3 + 1.1 * thread), 0.0, 1.0));
	ALBEDO = color + rim_color.rgb * crack * vein_light * beat;
}
