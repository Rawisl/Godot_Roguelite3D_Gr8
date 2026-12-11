extends Node
## Shows the first-visit Hazard card: open hazard_intro_test.tscn and press F6. The run starts as
## in the cheat scene (nothing is saved), jumps to the first boss wave, brings the boss out at once
## and pulls the commander into the Hazard room, where the card opens. The card counts as unseen
## for this run only. The cheat panel (PageUp) still works for the rest of the fight.

## Plays with the phone controls and layouts, as on a phone.
@export var phone_mode := true
## Window size in pixels while phone_mode is on: 1560x720 is 19.5:9, 1280x720 is 16:9.
@export var window_size := Vector2i(1560, 720)


func _enter_tree() -> void:
	# Before the HUD's _ready, which lays it out for a phone or a desktop.
	PhoneInput.enabled = phone_mode
	Input.emulate_touch_from_mouse = phone_mode
	var window := get_window()
	if phone_mode and window.mode == Window.MODE_WINDOWED and not window.is_embedded():
		window.size = window_size
		window.move_to_center()


func _ready() -> void:
	# This scene never saves, so every save attempt would open the "not saved" notice over the card.
	_mute_save_notice(true)
	await EventBus.run_started
	await get_tree().process_frame
	var seen: Dictionary = SaveManager.get_section(SaveManager.FLAGS).get("guide_seen", {})
	seen.erase(HazardIntro.SEEN_KEY)
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var cheat := get_parent().get_node(^"CheatPanel")
	var boss_wave := 1
	while not waves.is_boss_wave(boss_wave) and boss_wave < 100:
		boss_wave += 1
	cheat.call(&"jump_to_wave", boss_wave)
	waves._start_next_wave()
	await get_tree().process_frame
	waves._release_pending_boss()
	while waves.wave_state != Enums.WaveState.BOSS_COMBAT:
		await get_tree().process_frame
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var boss := waves._boss_instance as Node3D
	if commander != null and boss != null:
		commander.global_position = boss.global_position + Vector3(2.5, 0, 2.5)
	# A notice (this scene never saves) or the open card drawer would hold the pull back.
	var drawer := get_parent().find_child("RewardPick", true, false)
	while not waves.hazard_trial.is_active():
		await get_tree().create_timer(0.5).timeout
		ScreenManager.close_all_dialogs()
		if drawer != null and drawer.has_method(&"collapse"):
			drawer.call(&"collapse")
		waves.hazard_trial.force_entry()


func _exit_tree() -> void:
	_mute_save_notice(false)


func _mute_save_notice(mute: bool) -> void:
	var notice := Callable(ScreenManager, &"_on_save_failed")
	if mute and EventBus.save_failed.is_connected(notice):
		EventBus.save_failed.disconnect(notice)
	elif not mute and not EventBus.save_failed.is_connected(notice):
		EventBus.save_failed.connect(notice)
