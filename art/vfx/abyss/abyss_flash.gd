class_name AbyssFlash
extends OmniLight3D
## The light a heavy blow throws on the ground and on whoever stands near. One at a time for each blow, short, and left
## out while flashing is reduced. Runs on arena time.

var _seconds := 0.3
var _age := 0.0
var _peak := 3.0


static func light(parent: Node, at: Vector3, look: DemonFxLook, reach: float = 9.0, peak: float = 4.0, seconds: float = 0.3) -> void:
	CoopMode.echo(&"abyss_flash", &"light", [parent, at, look, reach, peak, seconds])
	if GameState.get_setting(&"reduce_flash", false) == true:
		return
	var flash := AbyssPool.take(parent, AbyssFlash) as AbyssFlash
	flash.name = "Flash"
	flash.shadow_enabled = false
	flash.light_color = look.glow.lerp(look.core, 0.35)
	flash.omni_range = reach
	flash.global_position = at
	flash._peak = peak
	flash._seconds = maxf(seconds, 0.05)
	flash._age = 0.0
	flash.light_energy = peak


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	var left := 1.0 - _age / _seconds
	light_energy = _peak * left * left
