extends "res://levels/cave/enemies/cave_enemy.gd"
## Ice bones. Each blow that lands on the commander chills it: slower with every stack, and the
## third freezes it where it stands for a moment. The stacks are shared by the whole pack.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")

const CHILL := &"cave_chill"


static var _bones_data_defaults: IceBonesData

## This unit's numbers, from its data (IceBonesData). The defaults when the data is of another kind,
## as in a preview or a test.
func _bones_data() -> IceBonesData:
	if data is IceBonesData:
		return data as IceBonesData
	if _bones_data_defaults == null:
		_bones_data_defaults = IceBonesData.new()
	return _bones_data_defaults


func _execute_melee_strike() -> void:
	var hero: Node3D = current_target if _is_hero(current_target) else null
	var before: int = hero.health.hp if hero != null else 0
	super()
	if hero != null and hero.health.hp < before:
		chill(hero, _bones_data())


static func chill(hero: Node3D, numbers: IceBonesData) -> void:
	# Game time, so the window keeps its length at x2 and x3.
	var now := TimeManager.game_time
	var held: Array = hero.get_meta(CHILL, [0, 0.0])
	var stacks: int = held[0] if now <= held[1] else 0
	stacks += 1
	var holder := hero.get_parent()
	if stacks >= numbers.chill_stacks:
		stacks = 0
		if hero.has_method(&"apply_stun") and hero.apply_stun(numbers.freeze_seconds):
			_freeze(hero, numbers.freeze_seconds)
	else:
		slow_commander(hero, numbers.slow_per_stack * stacks, numbers.chill_seconds)
		# Frost creeping up the legs, more of it with every stack.
		Fx.spikes(holder, hero.global_position, 0.55, 3 * stacks, 0.3 + 0.2 * stacks, 0.0, 0.5)
		Fx.flash(holder, hero.global_position + Vector3.UP, Fx.FROST, 1.2 + 0.5 * stacks)
	hero.set_meta(CHILL, [stacks, now + numbers.chill_seconds])


## Crystals close round the commander for as long as it is frozen, then burst.
static func _freeze(hero: Node3D, seconds: float) -> void:
	var prison := Node3D.new()
	prison.name = "Frozen"
	hero.add_child(prison)
	# The shell round the body, thin enough to see the fox through, then the crystals at its foot.
	_crystal(prison, Vector3(0.0, -0.1, 0.0), Vector3(1.5, 2.5, 1.5), Basis(), 0.28)
	for i in 9:
		var turn := TAU * i / 9.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var tall := randf_range(0.7, 1.7) if i % 3 != 0 else 2.0
		var lean := Basis(out.cross(Vector3.UP).normalized(), randf_range(0.05, 0.3))
		_crystal(prison, out * randf_range(0.55, 0.75), Vector3(tall * 0.28, tall, tall * 0.28), lean, 0.75)
	var holder := hero.get_parent()
	Fx.flash(holder, hero.global_position + Vector3.UP * 1.1, Fx.PALE, 3.6, 0.3)
	Fx.ring(holder, hero.global_position, 2.0, Fx.FROST)
	var tween := prison.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(func() -> void:
		var at := prison.global_position
		Fx.shards(holder, at + Vector3.UP, 20, 2.4, 0.4, 0.55)
		Fx.cloud(holder, at + Vector3.UP * 0.6, 1.0, 12, 0.8, Fx.FROST)
		prison.queue_free())


static func _crystal(parent: Node3D, at: Vector3, size: Vector3, lean: Basis, alpha: float) -> void:
	var crystal := MeshInstance3D.new()
	crystal.mesh = Fx.spike_mesh()
	crystal.material_override = Fx.ice_material(alpha)
	crystal.position = at
	crystal.basis = lean
	crystal.scale = size * Vector3(1.0, 0.05, 1.0)
	parent.add_child(crystal)
	crystal.create_tween().tween_property(crystal, "scale", size, 0.12).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
