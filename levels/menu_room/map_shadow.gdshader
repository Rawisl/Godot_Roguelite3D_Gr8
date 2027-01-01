shader_type canvas_item;
render_mode unshaded;

// The soft shadow of a picture held over the map: its outline, blurred. The drawing colour is the shadow's.
uniform float softness = 15.0;

varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	float cover = texture(TEXTURE, UV).a;
	for (int i = 0; i < 16; i++) {
		float turn = float(i) * 2.39996;
		vec2 away = vec2(cos(turn), sin(turn)) * sqrt((float(i) + 0.5) / 16.0) * softness * 1.7;
		cover += texture(TEXTURE, UV + away * TEXTURE_PIXEL_SIZE).a;
	}
	COLOR = vec4(tone.rgb, tone.a * cover / 17.0);
}
