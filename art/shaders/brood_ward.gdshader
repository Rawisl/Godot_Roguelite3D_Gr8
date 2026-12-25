shader_type spatial;
// The cover the Brood Queen lays over a whelp (BroodWard): a dome of scales seen by the light in their seams and along
// its outline. It grows up from the ground, light runs up its seams like blood through veins, a blow on it sends a ring
// over it, and at the end the scales drift apart. COLOR.rgb tells how far a point is from each edge of its scale, UV2.x
// its chance, CUSTOM0.xyz its middle.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 shell_color : source_color = vec4(0.349, 1.0, 0.8, 0.16);
uniform vec4 seam_color : source_color = vec4(0.349, 1.0, 0.8, 0.8);
uniform vec4 bright_color : source_color = vec4(0.88, 1.0, 0.96, 1.0);
uniform float seam_width : hint_range(0.0, 0.5) = 0.06;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
// Set by the script: seconds, how far it has grown, how far it has come apart; the side it was struck on and how far the
// ring of that has run, 1 when it is over.
uniform float clock = 0.0;
uniform float grown = 1.0;
uniform float apart = 0.0;
uniform vec3 struck = vec3(0.0, 1.0, 0.0);
uniform float ring = 1.0;

varying float chance;
varying vec3 dome;
varying vec3 edges;

void vertex() {
	chance = UV2.x;
	edges = COLOR.rgb;
	dome = VERTEX;
	vec3 middle = CUSTOM0.xyz;
	float loose = smoothstep(0.0, 0.7, apart * 1.3 - chance * 0.3);
	float off = acos(clamp(dot(normalize(middle), normalize(struck)), -1.0, 1.0)) / 2.4;
	VERTEX += NORMAL * (0.02 * sin(clock * 3.0 + chance * 6.3) - (1.0 - smoothstep(0.0, 0.2, abs(off - ring))) * (1.0 - ring) * 0.16);
	VERTEX = mix(VERTEX, middle, loose * 0.6) + normalize(middle) * loose * (0.4 + chance * 0.8);
}

void fragment() {
	float clouds = texture(noise_texture, vec2(atan(dome.z, dome.x) * 0.32, dome.y * 0.5 - clock * 0.12)).r;
	float off = acos(clamp(dot(normalize(dome), normalize(struck)), -1.0, 1.0)) / 2.4;
	float hit = exp(-pow((off - ring) / 0.09, 2.0)) * (1.0 - ring);
	float near = min(edges.x, min(edges.y, edges.z));
	float seam = exp(-pow(near / seam_width, 2.0)) + 0.3 * exp(-near / (seam_width * 2.5));
	float rim = pow(1.0 - abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW)), 2.0);
	float vein = pow(0.5 + 0.5 * sin(dome.y * 7.0 - clock * 4.0 + clouds * 5.0), 4.0);
	float edge_up = grown * 1.2 - dome.y - clouds * 0.15;
	float shown = smoothstep(0.0, 0.12, edge_up) * (1.0 - smoothstep(0.4, 1.0, apart));
	float growing = exp(-edge_up * 7.0) * step(grown, 0.999);
	vec3 color = shell_color.rgb * shell_color.a * (0.5 + clouds) + seam_color.rgb * seam * seam_color.a * (0.35 + 0.65 * vein) + seam_color.rgb * rim * 0.3;
	color += bright_color.rgb * (hit * (0.35 + seam) + growing * 0.7 + seam * vein * 0.25);
	ALBEDO = color * shown;
}
