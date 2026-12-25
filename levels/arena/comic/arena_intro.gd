extends "res://levels/comic_intro.gd"


func _init() -> void:
	pages = [
		[preload("arena_1.png"), 54, &"narrator", &"comic.arena.1"],
		[preload("arena_2.png"), 0, &"guard", &"comic.arena.2"],
		[preload("arena_3.png"), 40, &"soldier", &"comic.arena.3"],
		[preload("arena_4.png"), 72, &"fox", &"comic.arena.4"],
		[preload("arena_5.png"), 40, &"fox", &"comic.arena.5"],
	]
