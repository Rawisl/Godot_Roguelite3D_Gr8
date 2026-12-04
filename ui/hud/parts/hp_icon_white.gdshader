shader_type canvas_item;
// Paints the whole shape of an icon in one flat colour and keeps only its alpha, so a cream or
// shaded source still reads as pure white on top of the HP bar.

uniform vec4 icon_color : source_color = vec4(1.0);

void fragment() {
	COLOR = vec4(icon_color.rgb, texture(TEXTURE, UV).a * COLOR.a);
}
