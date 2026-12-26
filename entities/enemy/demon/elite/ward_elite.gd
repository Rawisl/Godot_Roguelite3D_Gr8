extends DemonEliteMove
## Once it meets the commander it breaks off its crest and plants it. The ward is the crest's then, and red: besides
## keeping effects off the demons in it, it makes them hit harder. Broken by the commander, it stuns them all.

const TOTEM := "res://entities/enemy/demon/elite/ward_totem.tscn"
const AHEAD := 2.5

var totem: WardTotem


func is_planted() -> bool:
	return is_instance_valid(totem) and not totem.is_dead


func _wants() -> bool:
	return not is_planted() and hero_within(data().elite_range) != null


func _begin() -> void:
	face(hero().global_position)
	unit.play_strike(&"blow", data().elite_windup)
	unit._show_windup(data().elite_windup)


func _run(_delta: float) -> void:
	if age < data().elite_windup:
		return
	totem = (load(TOTEM) as PackedScene).instantiate() as WardTotem
	var at := feet() + unit._facing() * AHEAD * unit.scale.x
	totem.position = NavigationServer3D.map_get_closest_point(unit.nav.get_navigation_map(), at) * Vector3(1.0, 0.0, 1.0)
	totem.bearer = unit as WardBearer
	unit.get_parent().add_child(totem)
	totem.broken.connect(_show_own_ward)
	totem.expired.connect(_show_own_ward)
	(unit as WardBearer).show_ward(false)
	unit._sound_attack(&"enemy_siege")
	finish()


func _show_own_ward() -> void:
	if is_instance_valid(unit) and not unit.is_dead:
		(unit as WardBearer).show_ward(true)


func _linger(_delta: float) -> void:
	if is_planted():
		rest_left = data().elite_rest


func end() -> void:
	if is_planted():
		totem.cull(&"OWNER_GONE")
