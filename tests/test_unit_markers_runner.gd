extends Node

## Automated test runner for the straggler outline (UnitMarkers):
## - an older wave's unit gets the outline of its age tier on every mesh of its model
## - the Knight's invulnerability glow borrows the overlay slot and hands the outline back when it
##   ends, also when the tier changed during the glow
## - a unit back on the newest wave loses the outline without clearing a glow in progress

const KNIGHT_SCENE: PackedScene = preload("res://entities/enemy/knight.tscn")

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("             AUTOMATED UNIT MARKERS TEST               ")
	print("=======================================================")

	await test_outline_by_age()
	await test_outline_survives_invulnerability()
	await test_tier_change_during_invulnerability()
	await test_outline_cleared_under_glow()

	EventBus.wave_started.emit(1, false)
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


## A Knight of wave 1 at the start of a fresh run.
func _new_knight() -> Enemy:
	EventBus.wave_started.emit(1, false)
	var knight := KNIGHT_SCENE.instantiate() as Enemy
	knight.spawn_wave = 1
	add_child(knight)
	await get_tree().process_frame
	return knight


## The model's meshes, the ones the invulnerability glow covers.
func _meshes(knight: Enemy) -> Array[GeometryInstance3D]:
	var list: Array[GeometryInstance3D] = []
	for node in knight.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		list.append(node as GeometryInstance3D)
	return list


## True when every mesh of the model shows `mat` as its overlay.
func _all_show(knight: Enemy, mat: Material) -> bool:
	var meshes := _meshes(knight)
	if meshes.is_empty():
		return false
	for m in meshes:
		if m.material_overlay != mat:
			return false
	return true


func _tier_material(tier: int) -> Material:
	return UnitMarkers.OUTLINE_MATERIALS[tier - 1]


func _markers(knight: Enemy) -> UnitMarkers:
	return knight.get_node(^"UnitMarkers") as UnitMarkers


func test_outline_by_age() -> void:
	print("\n[CASE] test_outline_by_age")
	var knight: Enemy = await _new_knight()
	assert_true(_all_show(knight, null), "A unit of the newest wave has no outline")
	EventBus.wave_started.emit(2, false)
	assert_true(_markers(knight).get_age_tier() == 1 and _all_show(knight, _tier_material(1)), "One wave behind: tier 1 outline on every mesh")
	knight.free()


func test_outline_survives_invulnerability() -> void:
	print("\n[CASE] test_outline_survives_invulnerability")
	var knight: Enemy = await _new_knight()
	EventBus.wave_started.emit(2, false)
	knight._set_model_flag(&"set_invulnerable", true)
	var glowing := true
	for m in _meshes(knight):
		glowing = glowing and m.material_overlay != null and not UnitMarkers.is_outline(m.material_overlay)
	assert_true(glowing, "The invulnerability glow takes the overlay slot")
	knight._set_model_flag(&"set_invulnerable", false)
	assert_true(_markers(knight).get_age_tier() == 1 and _all_show(knight, _tier_material(1)), "Invulnerability ends: the tier 1 outline is back")
	knight.free()


func test_tier_change_during_invulnerability() -> void:
	print("\n[CASE] test_tier_change_during_invulnerability")
	var knight: Enemy = await _new_knight()
	EventBus.wave_started.emit(2, false)
	knight._set_model_flag(&"set_invulnerable", true)
	EventBus.wave_started.emit(3, false)
	var kept_glow := true
	for m in _meshes(knight):
		kept_glow = kept_glow and not UnitMarkers.is_outline(m.material_overlay)
	assert_true(kept_glow, "A new tier during the glow does not overwrite the glow")
	knight._set_model_flag(&"set_invulnerable", false)
	assert_true(_markers(knight).get_age_tier() == 2 and _all_show(knight, _tier_material(2)), "Invulnerability ends: the outline of the new tier 2 shows")
	knight.free()


func test_outline_cleared_under_glow() -> void:
	print("\n[CASE] test_outline_cleared_under_glow")
	var knight: Enemy = await _new_knight()
	EventBus.wave_started.emit(2, false)
	knight._set_model_flag(&"set_invulnerable", true)
	# A new run starts while the glow is on: the unit is no straggler any more.
	EventBus.wave_started.emit(1, false)
	var kept_glow := true
	for m in _meshes(knight):
		kept_glow = kept_glow and m.material_overlay != null
	assert_true(kept_glow, "Dropping the outline leaves the glow on")
	knight._set_model_flag(&"set_invulnerable", false)
	assert_true(_markers(knight).get_age_tier() == 0 and _all_show(knight, null), "Invulnerability ends with no outline to bring back")
	knight.free()
