extends "res://levels/comic_intro.gd"
## Shown once the inferno is won: the crystal breaks and the Dark Point's story starts from there.


func _init() -> void:
	pages = [
		[preload("inferno_end_1.png"), 40, &"scout", &"comic.inferno_end.1"],
		[preload("inferno_end_2.png"), 40, &"fox", &"comic.inferno_end.2"],
		[preload("inferno_end_3.png"), 40, &"mystery", &"comic.inferno_end.3"],
	]
