extends "res://art/cards/portraits/portrait_studio.gd"
## Renders campaign 1's bosses in their looks with the studio of the card portraits: the wave card
## (art/cards/portraits/<look>.png), the intro splash (ui/screens/bulwark_intro/looks/<look>.png,
## which finish_pictures.py then outlines). Run it with a window, not headless, then the script:
##   godot --path . tools/boss_looks/pictures.tscn
##   python tools/boss_looks/finish_pictures.py

const SPLASH_DIR := "res://ui/screens/bulwark_intro/looks/"
## Look -> boss scene, wave, pose, seconds into it, turn; share of the height on the card, its zoom.
const BOSSES := {
	&"gatebreaker": ["bulwark", 5, &"melee/Melee_2H_Idle", 0.3, 28.0, 0.62, 1.0],
	&"iron_wall": ["bulwark", 15, &"melee/Melee_Blocking", 0.3, 20.0, 0.62, 1.0],
	&"butcher": ["bulwark", 25, &"melee/Melee_2H_Idle", 0.3, 28.0, 0.66, 1.0],
	&"white_bone": ["skeletal_centipede", 10, &"walk", 0.05, 32.0, 0.85, 1.05],
	&"stinger": ["skeletal_centipede", 20, &"walk", 0.05, 32.0, 0.95, 1.0],
	&"night_blade": ["skeletal_centipede", 30, &"walk", 0.05, 32.0, 0.85, 1.0],
	&"soul_caller": ["necromancer/necromancer", 31, &"general/Idle_A", 0.4, 24.0, 0.62, 1.0],
}


func _ready() -> void:
	size = Vector2i(1254, 1254)
	_build_studio()
	# The looks have lighter bone and steel than the studio's lamps were set for.
	for light in _viewport.find_children("*", "DirectionalLight3D", true, false):
		(light as DirectionalLight3D).light_energy *= 0.62
	for look: StringName in BOSSES:
		await _boss(look)
	print("Boss pictures done: %d" % BOSSES.size())
	get_tree().quit()


func _boss(look: StringName) -> void:
	var set_up: Array = BOSSES[look]
	var boss := (load("res://entities/enemy/%s.tscn" % set_up[0]) as PackedScene).instantiate() as BossEnemy
	boss.spawn_wave = set_up[1]
	_stage.add_child(boss)
	boss.set_physics_process(false)
	boss.set_process(false)
	boss.position = Vector3.ZERO
	boss.rotation_degrees.y = set_up[4]
	boss.anim_player.play(set_up[2])
	boss.anim_player.seek(set_up[3], true)
	boss.anim_player.pause()
	for i in 4:
		await get_tree().process_frame
	var box := _bounds(boss.get_node(^"Model") as Node3D)
	_viewport.size = Vector2i(1254, 1254)
	# The centipedes reach far to the side.
	_frame(box, 1.0, 0.68 if boss is SkeletalCentipede else 0.92, 0.0, 0.0)
	await _picture(SPLASH_DIR + "%s.png" % look)
	_viewport.size = Vector2i(468, 408)
	_frame(box, set_up[5], set_up[6], 0.0, 0.0)
	await _picture(OUT_DIR + "%s.png" % look)
	boss.free()


func _picture(path: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	_viewport.get_texture().get_image().save_png(path)
	print("Picture %s" % path)
