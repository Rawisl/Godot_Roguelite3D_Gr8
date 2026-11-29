extends Button

func _make_custom_tooltip(for_text: String) -> Object:
	var panel := PanelContainer.new()
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#302722")
	surface.set_border_width_all(2)
	surface.border_color = Color("#967650")
	surface.content_margin_left = 14
	surface.content_margin_right = 14
	surface.content_margin_top = 8
	surface.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", surface)
	var label := Label.new()
	label.text = for_text
	label.add_theme_color_override("font_color", Color("#fff0d4"))
	label.add_theme_font_size_override("font_size", 22)
	panel.add_child(label)
	return panel
