class_name DragonHalo
extends MeshInstance3D
## Light in the air round something hot of the Black Dragon. It hangs on a part or stands in the world, swells while it
## gathers, trembles while it burns, and goes out. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_halo.tres")
const FADE_TIME := 0.2

var _seconds := 1.0
var _age := 0.0
var _peak := 1.0
## It grows until its end instead of being there at once.
var _gathers := false
var _calm := 1.0
var _let_go := -1.0


## On a part for so many seconds, swelling to width metres.
static func gather(part: Node3D, seconds: float, width: float, look: DemonFxLook, power: float = 1.0) -> DragonHalo:
	CoopMode.echo(&"dragon_halo", &"gather", [part, seconds, width, look, power])
	var halo := _on(part, seconds, width, look, power)
	halo._gathers = true
	halo._show()
	CoopMode.track(halo)
	return halo


## On a part, as bright all the while.
static func burn(part: Node3D, seconds: float, width: float, look: DemonFxLook, power: float = 1.0) -> DragonHalo:
	CoopMode.echo(&"dragon_halo", &"burn", [part, seconds, width, look, power])
	var made := _on(part, seconds, width, look, power)
	CoopMode.track(made)
	return made


## In the world for a moment.
static func flash(parent: Node, at: Vector3, width: float, look: DemonFxLook, seconds: float, power: float = 1.0) -> void:
	CoopMode.echo(&"dragon_halo", &"flash", [parent, at, width, look, seconds, power])
	var halo := AbyssPool.take(parent, DragonHalo) as DragonHalo
	halo._dress(seconds, width, look, power)
	halo.global_position = at
	halo._show()


static func _on(part: Node3D, seconds: float, width: float, look: DemonFxLook, power: float) -> DragonHalo:
	var halo := DragonHalo.new()
	part.add_child(halo)
	halo._dress(seconds, width, look, power)
	halo._show()
	return halo


func _dress(seconds: float, width: float, look: DemonFxLook, power: float) -> void:
	name = "Halo"
	if mesh == null:
		mesh = QuadMesh.new()
		material_override = LOOK
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_to_group(HitReactionManager.NO_FLASH_GROUP)
	(mesh as QuadMesh).size = Vector2.ONE * width
	_seconds = maxf(seconds, 0.05)
	_age = 0.0
	_peak = power
	_gathers = false
	_let_go = -1.0
	_calm = 0.4 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	look.paint(self)


func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	if _let_go < 0.0:
		_let_go = 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= _seconds:
		stop()
	if _let_go >= 0.0:
		_let_go += delta
		if _let_go >= FADE_TIME:
			AbyssPool.give_back(self)
			return
	_show()


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	var lit := share * share if _gathers else 1.0 - share * (0.75 if get_parent() is AbyssPool else 0.0)
	lit *= (1.0 - clampf(_let_go / FADE_TIME, 0.0, 1.0)) * (0.88 + 0.12 * sin(_age * 41.0))
	ShaderParams.set_param(self, &"power", _peak * lit * _calm)
	ShaderParams.set_param(self, &"clock", _age)
