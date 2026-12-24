extends "res://levels/comic_intro.gd"


func _init() -> void:
	pages = [
		[preload("dark_1.png"), 120, &"hollow_king", &"comic.dark.1"],
		[preload("dark_2.png"), 45, &"narrator", &"comic.dark.2"],
		[preload("dark_3.png"), 112, &"fox", &"comic.dark.3"],
		[preload("dark_4.png"), 26, &"soldier", &"comic.dark.4"],
		[preload("dark_5.png"), 90, &"fox", &"comic.dark.5"],
		[preload("dark_6.png"), 99, &"fox", &"comic.dark.6"],
	]
