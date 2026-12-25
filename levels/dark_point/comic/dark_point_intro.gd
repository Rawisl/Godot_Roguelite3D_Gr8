extends "res://levels/comic_intro.gd"


func _init() -> void:
	pages = [
		[preload("dark_1.png"), 40, &"hollow_king", &"comic.dark.1"],
		[preload("dark_2.png"), 40, &"hollow_king", &"comic.dark.2"],
		[preload("dark_3.png"), 40, &"mage", &"comic.dark.3"],
		[preload("dark_4.png"), 40, &"narrator", &"comic.dark.4"],
		[preload("dark_5.png"), 40, &"fox", &"comic.dark.5"],
		[preload("dark_6.png"), 40, &"scout", &"comic.dark.6"],
		[preload("dark_7.png"), 40, &"soldier", &"comic.dark.7"],
		[preload("dark_8.png"), 40, &"soldier", &"comic.dark.8"],
		[preload("dark_9.png"), 40, &"fox", &"comic.dark.9"],
		[preload("dark_10.png"), 40, &"fox", &"comic.dark.10"],
	]
