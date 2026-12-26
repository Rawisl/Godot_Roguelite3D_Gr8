extends DemonEliteMove
## It tears its core out and sets it on the ground. As long as the core lies there it has no breath of its own: the core
## has it, elite_scale times as wide, and beats out waves with a gap in them. Broken by the commander, the core takes the
## furnace down with it: stunned for elite_seconds and hurt twice as much.

const CORE := "res://entities/enemy/demon/elite/furnace_core.tscn"
const AHEAD := 3.3
## Game seconds it stands there afterwards, empty.
const STAND := 1.5

var core: FurnaceCore


func is_out() -> bool:
	return is_instance_valid(core) and not core.is_dead


func _wants() -> bool:
	return not is_out() and hero_within(data().elite_range) != null


func _begin() -> void:
	face(hero().global_position)
	unit.play_strike(&"blow", data().elite_windup)
	unit.charge_on("Body", data().elite_windup, 2.0, LivingFurnace.MOUTH_OFFSET)


func _run(_delta: float) -> void:
	if age < data().elite_windup:
		return
	core = (load(CORE) as PackedScene).instantiate() as FurnaceCore
	core.position = _spot()
	core.furnace = unit as LivingFurnace
	unit.get_parent().add_child(core)
	core.broken.connect(_on_broken)
	core.expired.connect(_on_expired)
	(unit as LivingFurnace).show_breath(false)
	unit._sound_attack(&"enemy_siege")
	DemonImpact.play(unit.get_parent(), DemonArea.circle(core.position, 1.6), unit.look_of_fx(), 0.8)
	unit._recover_left = STAND
	finish()


func _spot() -> Vector3:
	var at := feet() + unit._facing() * AHEAD * unit.scale.x
	return NavigationServer3D.map_get_closest_point(unit.nav.get_navigation_map(), at) * Vector3(1.0, 0.0, 1.0)


func _linger(_delta: float) -> void:
	# The rest counts from when it has its core again.
	if is_out():
		rest_left = data().elite_rest


func _on_broken() -> void:
	if not is_instance_valid(unit) or unit.is_dead:
		return
	var furnace := unit as LivingFurnace
	furnace.show_breath(true)
	furnace.lie_open(data().elite_seconds)


## Back into its chest.
func _on_expired() -> void:
	if not is_instance_valid(unit) or unit.is_dead:
		return
	var furnace := unit as LivingFurnace
	furnace.show_breath(true)
	furnace.charge_on("Body", 0.5, 1.6, LivingFurnace.MOUTH_OFFSET)


func end() -> void:
	if is_out():
		core.cull(&"OWNER_GONE")
