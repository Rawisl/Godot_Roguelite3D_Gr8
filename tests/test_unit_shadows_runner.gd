extends Node3D
## Test for UnitShadows: who gets a spot instead of a real shadow, and where it lies.
## Not shipped. Run with F6 or headless, prints OK/FAIL per case then quits.

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")

var _pass := 0
var _fail := 0
var _spots: UnitShadows


func _ready() -> void:
	# This machine's own settings are read as the game starts; they come first.
	await _frames(3)
	for key in QualitySettings.KEYS:
		GameState._settings.erase(key)
	var hero := CharacterBody3D.new()
	hero.add_to_group(&"commander")
	hero.position = Vector3(-30.0, 0.0, 0.0)
	add_child(hero)
	EventBus.settings_changed.emit(&"settings", &"shadow_quality", QualitySettings.SHADOW_LOW)
	var applier := QualityApplier.new()
	add_child(applier)
	_spots = applier.get_node_or_null(^"UnitShadows") as UnitShadows
	_check("every level with a QualityApplier has it", _spots != null)
	await _frames(3)
	_check("no units: only the commander has a spot", _spots.count() == 1)

	var unit := _spawn(GRUNT, Vector3(3.0, 0.0, 2.0))
	await _frames(4)
	_check("a unit gets a spot and casts no real shadow", _casting(unit).is_empty() and _spots.count() == 2)
	# Read from the buffer it sends: without a window the renderer hands nothing back.
	var row := _spots._buffer
	var at := Transform3D(Vector3(row[0], row[4], row[8]), Vector3(row[1], row[5], row[9]), Vector3(row[2], row[6], row[10]),
			Vector3(row[3], row[7], row[11]))
	_check("the spot lies flat under it", at.origin.distance_to(unit.global_position) < 0.1 and at.basis.y.normalized().dot(Vector3.UP) > 0.99)
	_check("its size follows the unit (%.2f m)" % at.basis.x.length(), is_equal_approx(at.basis.x.length(), unit.nav.radius * unit.scale.x * _spots.spread))
	unit.hide()
	await _frames(2)
	_check("a hidden unit has none", _spots.count() == 1)
	unit.show()
	unit.in_dark = true
	await _frames(2)
	_check("nor has one the dark hides", _spots.count() == 1)
	unit.in_dark = false
	unit.is_dead = true
	await _frames(2)
	_check("nor has a dead one", _spots.count() == 1)
	unit.free()

	EventBus.settings_changed.emit(&"settings", &"shadow_quality", QualitySettings.SHADOW_HIGH)
	unit = _spawn(GRUNT, Vector3.ZERO)
	var boss := _spawn(BULWARK, Vector3(10.0, 0.0, 0.0))
	await _frames(4)
	_check("shadows on High: spots all the same, for a boss as well", _casting(unit).is_empty() and _casting(boss).is_empty()
			and _spots.count() == 3)
	boss.free()
	unit.free()

	for i in UnitShadows.STEP + 6:
		_spawn(GRUNT, Vector3(i % 10 * 2.0, 0.0, floorf(i / 10.0) * 2.0))
	await _frames(4)
	_check("a crowd past the size of the buffer", _spots.count() == UnitShadows.STEP + 7)
	for unit_left in get_tree().get_nodes_in_group(&"enemy"):
		unit_left.free()
	var hidden := _spawn(preload("res://entities/enemy/assassin.tscn"), Vector3(6.0, 0.0, 0.0))
	await _frames(4)
	_check("a unit in stealth has a spot too", hidden.is_in_stealth() and hidden.shows_on_ground() and _spots.count() == 2)

	var fox := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(fox)
	await _frames(2)
	fox.call(&"_apply_weapon", &"frost")
	var casting := _casting(fox.get_node(^"AimPivot"))
	_check("the commander and a new sword cast no real shadow %s" % [casting], casting.is_empty() and is_instance_valid(fox.get(&"_weapon_model")))
	for key in QualitySettings.KEYS:
		GameState._settings.erase(key)
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_pass += int(ok)
	_fail += int(not ok)
	print("%s %s" % ["OK  " if ok else "FAIL", what])


## The meshes under root that are still drawn into the shadow map.
func _casting(root: Node) -> Array[Node]:
	return root.find_children("*", "GeometryInstance3D", true, false).filter(func(mesh: GeometryInstance3D) -> bool:
		return mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _spawn(scene: PackedScene, at: Vector3) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.set_physics_process(false)
	return unit
