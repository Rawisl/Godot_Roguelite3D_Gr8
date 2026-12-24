extends "res://levels/comic_intro.gd"


func _init() -> void:
	pages = [
		[preload("cave_1.png"), 48, &"fox", &"comic.cave.1"],
		[preload("cave_2.png"), 65, &"fox", &"comic.cave.2"],
		[preload("cave_3.png"), 115, &"fox", &"comic.cave.3"],
		[preload("cave_4.png"), 52, &"scout", &"comic.cave.4"],
		[preload("cave_5.png"), 76, &"fox", &"comic.cave.5"],
	]
