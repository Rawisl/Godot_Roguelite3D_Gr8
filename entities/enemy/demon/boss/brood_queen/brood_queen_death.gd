class_name BroodQueenDeath
extends Node3D
## How the Brood Queen goes: she is thrown back, one front leg gives way, she comes down, turns her head to her eggs once
## more and falls. Then the fire of her nest takes her from the ends of her body inward, the lives of the eggs rise out of
## it, and with the last of her it goes up and out. The body itself plays BroodMotions' death; this puts light, dust and
## sound to it. Only a picture: she is dead from the first moment. Runs on arena time.

signal over

const LOOK := preload("res://art/vfx/demon/looks/brood.tres")
const BURN := preload("res://art/materials/brood_queen_burn.tres")
## Seconds of it: her chest, then all of her comes down; the fire begins, ends, and the last light is out.
const FIRST_FALL := 1.0
const LAST_FALL := 2.3
const FIRE_FROM := 2.75
const FIRE_FOR := 1.75
const LAST := 5.0
## Bones the ash comes off, in the order the fire gets to them.
const ASH: Array[String] = ["Tail6", "Tip1L", "Tip1R", "Tail4", "Head", "Neck2", "WingHandL", "WingHandR", "FootL", "FootR", "HandL", "HandR", "Tail2", "Neck1", "Hips", "Chest", "Body"]
const SOUL_RISE := 5.5
const SOUL_TIME := 1.5

var _queen: BroodQueen
var _body: BroodQueenModel
var _age := 0.0
## [second, what happens], in order.
var _beats: Array[Array] = []
var _burning: Array[ShaderMaterial] = []
var _skins: Array[MeshInstance3D] = []
var _is_burnt := false
var _ashes := 0
## [where it rises from, second it does, its light].
var _souls: Array[Array] = []


static func begin(queen: BroodQueen) -> BroodQueenDeath:
	var death := BroodQueenDeath.new()
	death.name = "Death"
	death._queen = queen
	death._body = queen.body()
	queen.add_child(death)
	death._lay_out()
	return death


func _lay_out() -> void:
	_body.fall(LAST - 0.6)
	var level := _level()
	_at(0.0, func() -> void:
		_body.light_up("Rim", 1.5)
		_body.light_up("Maw", 1.2)
		BroodGlow.flash(level, _nest(), 9.0, LOOK, 0.6, 1.0)
		AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, _nest(), Vector3.UP, 22, LOOK, 9.0, 55.0, 1.2))
	_at(0.35, func() -> void: BroodFire.rise(level, _nest(), 3.2, 1.3, LOOK, 0.9))
	_at(FIRST_FALL, func() -> void:
		_come_down(_body.mark("ArmR").global_position, 0.7)
		_queen.feel.play(&"first_fall"))
	_at(1.35, func() -> void:
		_body.light_up("Maw", 0.0)
		_body.light_up("Rim", 0.5))
	_at(LAST_FALL, func() -> void:
		_come_down(_body.global_position, 1.25)
		_queen.feel.play(&"last_fall"))
	# Her head comes down last, and her last breath goes out of it.
	_at(LAST_FALL + 0.3, func() -> void:
		var mouth := _body.mark("Mouth").global_position
		AbyssSparks.throw(level, AbyssSparks.Kind.SMOKE, mouth, _body.global_basis.z + Vector3.UP * 0.4, 8, LOOK, 3.0, 25.0, 0.3)
		AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, mouth, _body.global_basis.z + Vector3.UP, 8, LOOK, 2.0, 40.0, 0.3))
	_at(FIRE_FROM, _catch_fire)
	for i in BroodRig.EGGS:
		_at(FIRE_FROM + 0.35 + 0.15 * i, func() -> void: _free_soul(i))
	_at(FIRE_FROM + FIRE_FOR - 0.25, func() -> void:
		_body.put_out_hearth()
		var at := _nest()
		BroodFire.rise(level, Vector3(at.x, 0.2, at.z), 7.0, 1.6, LOOK, 0.8)
		BroodGlow.flash(level, at, 13.0, LOOK, 0.6, 1.2)
		AbyssFlash.light(level, at, LOOK, 14.0, 4.0, 0.5)
		BroodRibbon.arc(level, at * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.3, Vector3.BACK, 7.0, 360.0, LOOK, 2.4, 0.7, 0.9).as_veil(0.2).timed(0.05, 0.1, 0.6)
		AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, at, Vector3.UP, 26, LOOK, 5.0, 70.0, 2.0)
		AbyssSparks.throw(level, AbyssSparks.Kind.SMOKE, at, Vector3.UP, 12, LOOK, 4.0, 60.0, 2.0)
		_queen.feel.play(&"last_light"))


func _at(second: float, what: Callable) -> void:
	_beats.append([second, what])


## What it leaves in the world outlives her.
func _level() -> Node:
	return _queen.get_parent()


func _nest() -> Vector3:
	return _body.mark("NestMark").global_position + Vector3.UP * 0.4


## The weight of her on the ground.
func _come_down(at: Vector3, weight: float) -> void:
	var ground := at * Vector3(1.0, 0.0, 1.0)
	AbyssRupture.burst(_level(), ground, 4.2 * weight, 8, LOOK, 0.6 * weight).with_stones(4, 10).smoulder(1.4)
	for i in 6:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0)
		AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, ground + out * 2.2 * weight + Vector3.UP * 0.3, out + Vector3.UP * 0.35, 3, LOOK, 4.0 * weight, 25.0, 0.6)


func _catch_fire() -> void:
	for part: String in ["Skin", "BroodFull", "BroodOpen"]:
		var mesh := _body.find_child(part, true, false) as MeshInstance3D
		if mesh == null:
			continue
		_skins.append(mesh)
		for i in mesh.mesh.get_surface_count():
			var was := mesh.get_active_material(i) as ShaderMaterial
			var is_flesh := was != null and was.get_shader_parameter(&"albedo_texture") != null
			var burn := BURN.duplicate() as ShaderMaterial
			burn.set_shader_parameter(&"heart", BroodRig.NEST + Vector3.DOWN * 0.7)
			if not is_flesh:
				burn.set_shader_parameter(&"albedo_color", Color(0.12, 0.05, 0.2))
			mesh.set_surface_override_material(i, burn)
			_burning.append(burn)
	_body.enrage(BroodQueenModel.LAST_ANGER, 1.0)


## The life of an egg that will not hatch: a light that winds upward and goes out.
func _free_soul(index: int) -> void:
	var soul := Node3D.new()
	_level().add_child(soul)
	soul.global_position = _body.egg_place(index)
	var light := BroodGlow.hang(soul, 1.7, LOOK, 1.1)
	var trail := AbyssSparks.stream(soul, AbyssSparks.Kind.MOTE, 9, LOOK)
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_max = 0.3
	trail.flow(true)
	AbyssSparks.throw(_level(), AbyssSparks.Kind.CHIP, soul.global_position, Vector3.UP, 4, LOOK, 4.0, 60.0, 0.2)
	_souls.append([soul.global_position, _age, light, soul])


func _process(delta: float) -> void:
	if TimeManager.is_paused:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	while not _beats.is_empty() and _beats[0][0] <= _age:
		(_beats.pop_front()[1] as Callable).call()
	_burn_on()
	_lift_souls()
	if _age >= LAST:
		_age = LAST
		set_process(false)
		over.emit()


func _burn_on() -> void:
	var share := clampf((_age - FIRE_FROM) / FIRE_FOR, 0.0, 1.0)
	if share <= 0.0 or _is_burnt:
		return
	for burn in _burning:
		burn.set_shader_parameter(&"burnt", share)
	if share >= 1.0 and not _is_burnt:
		_is_burnt = true
		# Nothing is left to be seen. The burnt materials come off now and go later, with this node: the renderer asks for
		# them once more after they are gone from a mesh.
		_body.hide_skin()
		for mesh in _skins:
			for i in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(i, null)
	var due := mini(ceili(share * 1.15 * ASH.size()), ASH.size())
	while _ashes < due:
		var at := _body.global_transform * _body.rig.place(ASH[_ashes]).origin
		_ashes += 1
		AbyssSparks.throw(_level(), AbyssSparks.Kind.MOTE, at, Vector3.UP, 7, LOOK, 2.4, 50.0, 0.9)
		AbyssSparks.throw(_level(), AbyssSparks.Kind.SMOKE, at, Vector3.UP, 2, LOOK, 1.6, 40.0, 0.6)
		BroodFire.rise(_level(), Vector3(at.x, maxf(at.y - 0.7, 0.05), at.z), 1.7, 0.55, LOOK, 0.6)


func _lift_souls() -> void:
	for i in _souls.size():
		var facts := _souls[i]
		if not is_instance_valid(facts[3]):
			continue
		var share := (_age - (facts[1] as float)) / SOUL_TIME
		var soul := facts[3] as Node3D
		if share >= 1.0:
			soul.queue_free()
			continue
		var turn := share * 5.0 + i * 0.9
		soul.global_position = (facts[0] as Vector3) + Vector3(sin(turn), 0.0, cos(turn)) * 0.9 * share + Vector3.UP * SOUL_RISE * share * share
		(facts[2] as BroodGlow).strength = 1.2 * sin(PI * pow(share, 0.6))


## Nothing of it stays behind when the level is left in the middle of it.
func _exit_tree() -> void:
	for facts in _souls:
		if is_instance_valid(facts[3]):
			(facts[3] as Node).queue_free()
