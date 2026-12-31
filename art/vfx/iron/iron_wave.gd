class_name IronWave
extends MeshInstance3D
## The force of a heavy blow running out over the ground: a low front of grit with a thread of fire in it, dust driven before
## it, and in its middle a flash of light that is gone at once. Runs on arena time.

const LOOK := preload("res://art/materials/iron_wave.tres")
const FLASH := preload("res://art/materials/iron_flash.tres")
const FLASH_TIME := 0.17
## Metres across its rays reach for a size of 1.
const FLASH_WIDE := 1.7

var _reach := 3.0
var _height := 0.7
var _seconds := 0.35
var _age := 0.0
var _flash_size := 1.0
var _own := 0.0
var _flash: MeshInstance3D


static func roll(parent: Node, at: Vector3, reach: float, look: DemonFxLook, height: float = 0.7, seconds: float = 0.36, flash: float = 1.0) -> IronWave:
	CoopMode.echo(&"iron_wave", &"roll", [parent, at, reach, look, height, seconds, flash])
	var wave := AbyssPool.take(parent, IronWave) as IronWave
	wave._build()
	wave.global_position = at
	wave.rotation.y = randf() * TAU
	wave._reach = reach
	wave._height = height
	wave._seconds = maxf(seconds, 0.05)
	wave._age = 0.0
	wave._own = randf()
	ShaderParams.set_param(wave, &"own", wave._own)
	ShaderParams.set_param(wave, &"dust_color", Color(look.dust, 1.0))
	ShaderParams.set_param(wave._flash, &"own", wave._own)
	wave._flash_size = flash * (0.45 if GameState.get_setting(&"reduce_flash", false) == true else 1.0)
	look.paint(wave)
	look.paint(wave._flash)
	ShaderParams.set_param(wave, &"fire", 1.0)
	wave._show()
	if reach > 1.5:
		IronDust.ring(parent, at, reach, seconds, look)
	CoopMode.track(wave)
	return wave


## The same without fire in it, for wind.
func cold() -> IronWave:
	CoopMode.refine(self, &"cold", [])
	ShaderParams.set_param(self, &"fire", 0.0)
	return self


## A flash alone, where iron meets something.
static func flash_at(parent: Node, at: Vector3, look: DemonFxLook, size: float) -> void:
	CoopMode.echo(&"iron_wave", &"flash_at", [parent, at, look, size])
	roll(parent, at, 0.01, look, 0.01, FLASH_TIME, size)


func _build() -> void:
	if _flash != null:
		return
	name = "IronWave"
	mesh = IronShapes.wave()
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	_flash.mesh = quad
	_flash.material_override = FLASH
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.top_level = true
	add_child(_flash)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= maxf(_seconds, FLASH_TIME):
		_flash.visible = false
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	var out := maxf(lerpf(0.12, 1.0, 1.0 - pow(1.0 - share, 2.2)) * _reach, 0.001)
	scale = Vector3(out, maxf(_height * (1.0 - share * 0.55), 0.001), out)
	ShaderParams.set_param(self, &"share", share)
	var lit := _age / FLASH_TIME
	_flash.visible = lit < 1.0
	if _flash.visible:
		var size := _flash_size * lerpf(0.55, 1.15, minf(lit * 2.5, 1.0)) * (1.0 - lit * lit * 0.6)
		_flash.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size * FLASH_WIDE), global_position + Vector3.UP * 0.5)
		ShaderParams.set_param(_flash, &"share", lit)
