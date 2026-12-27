extends "res://levels/comic_intro.gd"


func _init() -> void:
	pages = [
		[preload("inferno_1.png"), 40, &"narrator", &"comic.inferno.1"],
		[preload("inferno_2.png"), 40, &"scout", &"comic.inferno.2"],
		[preload("inferno_3.png"), 40, &"soldier", &"comic.inferno.3"],
		[preload("inferno_4.png"), 40, &"scout", &"comic.inferno.4"],
		[preload("inferno_5.png"), 40, &"fox", &"comic.inferno.5"],
		[preload("inferno_6.png"), 40, &"scout", &"comic.inferno.6"],
		[preload("inferno_7.png"), 40, &"fox", &"comic.inferno.7"],
	]
