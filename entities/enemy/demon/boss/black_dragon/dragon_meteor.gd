extends DemonMeteor
## A meteor of the Black Dragon: a hot stone in a shell of violet flame. It leaves the dragon's mouth in an arch, smoke
## behind it, over a red sign that turns faster the nearer it is, and breaks the ground where it lands.

const FLAMES := 9
const Sfx := preload("res://audio/black_dragon_sfx.gd")
const BLAZE := preload("res://art/materials/dragon_blaze.tres")
## From this strength on it lands as a large one.
const LARGE := 0.6

## Set before it falls.
var look: DemonFxLook
var strength := 0.6
var sounds: Sfx
## Told where it landed, whether it is a large one and whether it hurt the commander.
var landed := Callable()
var _hp_before := 0

var _mouth: Node3D
var _start := Vector3.INF
## Game seconds after the call it leaves the mouth, and metres it goes over the straight way.
var _leaves := 0.0
var _arch := 6.0
var _shell: MultiMeshInstance3D
var _smoke: DragonSmoke
var _last := Vector3.ZERO

## It comes out of a mouth so many seconds after it is called.
func come_from(mouth: Node3D, after: float, arch: float) -> void:
	CoopMode.repeat(self, &"come_from", [mouth, after, arch])
	_mouth = mouth
	_leaves = after
	_arch = arch


func fall(at: Vector3, radius: float, delay: float, strike: DemonStrike) -> void:
	CoopMode.repeat(self, &"fall", [at, radius, delay, strike])
	super(at, radius, delay, strike)
	DragonOmen.warn(self, global_position, radius, delay)
	_rock.scale = Vector3.ONE * (1.15 if strength >= LARGE else 0.75)


func _physics_process(delta: float) -> void:
	_hp_before = _hero_hp()
	super(delta)
	if _strike == null or is_queued_for_deletion():
		return
	if _mouth != null:
		_fly()
	if not _rock.visible:
		return
	if _shell == null:
		_dress()
	var way := _rock.position - _last
	if way.length_squared() > 0.0001 and _last != Vector3.ZERO:
		var back := -way.normalized()
		var side := back.cross(Vector3.UP if absf(back.y) < 0.95 else Vector3.RIGHT).normalized()
		var stance := Basis(side, back, side.cross(back))
		_shell.transform = Transform3D(stance.scaled(Vector3.ONE * _rock.scale.x), _rock.position)
	_last = _rock.position
	_smoke.position = _rock.position
	ShaderParams.set_param(_shell, &"clock", _age)


## Along an arch from where the mouth was as it left.
func _fly() -> void:
	_rock.visible = _age >= _leaves
	if not _rock.visible:
		return
	if not _start.is_finite():
		_start = to_local(_mouth.global_position) if is_instance_valid(_mouth) and _mouth.is_inside_tree() else Vector3.UP * drop_height
	var share := clampf((_age - _leaves) / maxf(_delay - _leaves, 0.05), 0.0, 1.0)
	# Quicker as it comes down.
	var along := lerpf(share, share * share, 0.35)
	_rock.position = _start.lerp(Vector3.ZERO, along) + Vector3.UP * _arch * 4.0 * along * (1.0 - along)


## The shell: flames swept back round the stone, long ones in the middle for a tail, and light round it all.
func _dress() -> void:
	_shell = MultiMeshInstance3D.new()
	DragonFlame.fill(_shell, FLAMES, BLAZE)
	add_child(_shell)
	if look != null:
		look.paint(_shell)
		DragonHalo.burn(_rock, _delay, 3.6, look, 0.8)
	for i in FLAMES:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var tail := i < 4
		DragonFlame.put(_shell, i, out * (0.1 if tail else 0.42) + Vector3.DOWN * 0.75, (Vector3.UP + out * (0.02 if tail else 0.16)).normalized(), 4.6 - 0.6 * i if tail else 2.3,
				1.7 if tail else 1.3, 1.0 if i % 3 == 0 else 0.0, float(i) / FLAMES, 1.6)
	ShaderParams.set_param(_shell, &"power", 1.0)
	_smoke = DragonSmoke.trail(self, 10 if strength >= LARGE else 5, look if look != null else DemonFxLook.new(), 0.25, 0.85 * _rock.scale.x)
	if strength >= LARGE and sounds != null:
		sounds.play(&"meteor_fall")


func _hero_hp() -> int:
	var hero := get_tree().get_first_node_in_group(&"commander")
	var health_of := hero.get(&"health") as HealthComponent if hero != null else null
	return health_of.hp if health_of != null else 0


func _show_landing() -> void:
	if landed.is_valid():
		landed.call(global_position, strength >= LARGE, _hero_hp() < _hp_before)
	if look == null:
		super()
		return
	var level := get_parent()
	var large := strength >= LARGE
	if sounds != null:
		sounds.play(&"meteor_hit" if large else &"meteor_hit_small")
	DragonFlame.burst(level, global_position, 3.2 if large else 1.7, _radius * 0.5, look, 0.6 if large else 0.42)
	DragonRing.roll(level, global_position + Vector3.UP * 0.05, _radius * 1.1, look, 0.7 if large else 0.35, 0.35)
	DragonRift.burst(level, global_position, _radius, 6 if large else 4, look, 0.9 if large else 0.5).with_stones(5 if large else 2, 9 if large else 4) \
			.smoulder(0.9 if large else 0.5).with_embers(8 if large else 4)
	DragonSmoke.puff(level, global_position + Vector3.UP * 0.4, Vector3.UP, 7 if large else 3, look, 5.0, _radius * 0.4, 1.2 if large else 0.8)
	if large:
		AbyssFlash.light(level, global_position + Vector3.UP, look, 7.0, 4.0, 0.3)
