class_name DragonBlaze
extends MultiMeshInstance3D
## Fire standing on ground the Black Dragon has set alight: low soft flames over the whole of it. The
## light goes first, a little smoke after. It goes with the pool it stands on. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_blaze.tres")
## Flames for each square metre, and the fewest and the most of them.
const DENSITY := 0.95
const FEWEST := 5
const MOST := 34
const RISE_TIME := 0.18
const DIE_TIME := 0.7

var _pool: Node
var _seconds := 1.0
var _age := 0.0
var _turn := 0.0
var _height := 1.0
var _smoked := false
var _middle := Vector3.ZERO
var _wide := 1.0
var _look: DemonFxLook


static func light(parent: Node, area: DemonArea, look: DemonFxLook, seconds: float, pool: Node, height: float = 1.0) -> DragonBlaze:
	CoopMode.echo(&"dragon_blaze", &"light", [parent, area, look, seconds, pool, height])
	var blaze := AbyssPool.take(parent, DragonBlaze) as DragonBlaze
	blaze.name = "Blaze"
	blaze.global_position = Vector3(0.0, 0.04, 0.0)
	blaze.extra_cull_margin = 4.0
	blaze._pool = pool
	blaze._look = look
	blaze._seconds = maxf(seconds, 0.2)
	blaze._age = 0.0
	blaze._turn = randf() * 30.0
	blaze._height = height
	blaze._smoked = false
	blaze._lay(area)
	look.paint(blaze)
	blaze._show()
	return blaze


func _lay(area: DemonArea) -> void:
	var ground := area.reach * area.width
	if area.shape == DemonArea.Shape.CIRCLE:
		ground = PI * area.reach * area.reach
	elif area.shape == DemonArea.Shape.CONE:
		ground = PI * area.reach * area.reach * area.arc_deg / 360.0
	_middle = area.origin + (area.way * area.reach * 0.5 if area.shape != DemonArea.Shape.CIRCLE else Vector3.ZERO)
	_wide = area.reach * (0.4 if area.shape != DemonArea.Shape.CIRCLE else 0.6)
	var count := clampi(roundi(ground * DENSITY), FEWEST, MOST)
	DragonFlame.fill(self, count, LOOK)
	for i in count:
		var at := area.point_at(fposmod(i * 0.618034 + 0.1, 1.0), fposmod(i * 0.754878, 1.0) * 2.0 - 1.0) * Vector3(1.0, 0.0, 1.0)
		var tall := randf_range(1.0, 2.3)
		# Few of them are hot enough to show orange.
		DragonFlame.put(self, i, at, Vector3(randf_range(-0.2, 0.2), 1.0, randf_range(-0.2, 0.2)).normalized(), tall, tall * randf_range(0.55, 0.85),
				1.0 if i % 6 == 0 else 0.0, randf(), randf_range(0.7, 1.15))


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	# Its pool was put out before its time.
	if not is_instance_valid(_pool) or _pool.is_queued_for_deletion():
		_seconds = minf(_seconds, _age + 0.2)
	if not _smoked and _age > _seconds - DIE_TIME * 0.5:
		_smoked = true
		DragonSmoke.puff(get_parent().get_parent(), _middle + Vector3.UP * 0.2, Vector3.UP, clampi(roundi(_wide * 2.0), 3, 7), _look, 1.6, _wide)
	if _age >= _seconds:
		_pool = null
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var up := smoothstep(0.0, RISE_TIME, _age) * (1.0 - smoothstep(_seconds - DIE_TIME, _seconds, _age))
	ShaderParams.set_param(self, &"power", maxf(up, 0.01) * _height)
	ShaderParams.set_param(self, &"clock", _turn + _age)
