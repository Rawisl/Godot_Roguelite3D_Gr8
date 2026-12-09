class_name TowerBuffFxManager
extends Node
## Ground rings under the towers that a tower card buffs: Trong thuong (purple) under Arrow towers
## and Bang gia (ice blue) under Cannon towers. A ring appears when the card is picked or when a
## tower of that type is built, and flashes once on the pick. The ring is a child of its tower, so
## it goes away with it. Nothing is added to the tower scenes.

const RING_MATERIALS := {
	TowerCards.WOUND: preload("res://art/materials/tower_buff_wound.tres"),
	TowerCards.FROST: preload("res://art/materials/tower_buff_frost.tres"),
}
## Tower type each card buffs.
const CARD_TOWER := {TowerCards.WOUND: &"arrow", TowerCards.FROST: &"cannon"}

## Radius of the ring in metres.
@export var ring_radius := 1.8
## Height above the tower base, enough to show over the floor and the wall top.
@export var ring_lift := 0.08
## Seconds the ring flashes after a pick.
@export var flash_time := 0.5

var _rings: Dictionary = {}  # Tower -> MeshInstance3D

func _ready() -> void:
	EventBus.tower_built.connect(_refresh.unbind(2))
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.run_started.connect(_refresh)

func _on_reward_picked(card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
	_refresh()
	if CARD_TOWER.has(card_id):
		for tower in _rings:
			if is_instance_valid(tower) and tower.data.id == CARD_TOWER[card_id]:
				_flash(_rings[tower])

func _refresh() -> void:
	for tower in _rings.keys():
		if not is_instance_valid(tower):
			_rings.erase(tower)
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or tower.data == null:
			continue
		var card := _card_for(tower)
		var wanted := card != &"" and TowerCards.card_level(get_tree(), card) > 0
		if wanted and not _rings.has(tower):
			_rings[tower] = _make_ring(tower, card)
		elif not wanted and _rings.has(tower):
			_rings[tower].queue_free()
			_rings.erase(tower)

func _card_for(tower: Tower) -> StringName:
	for card in CARD_TOWER:
		if CARD_TOWER[card] == tower.data.id:
			return card
	return &""

func has_ring(tower: Tower) -> bool:
	return _rings.has(tower) and is_instance_valid(_rings[tower])

func _make_ring(tower: Tower, card: StringName) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = "BuffRing"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (ring_radius + 1.0)
	ring.mesh = plane
	ring.material_override = (RING_MATERIALS[card] as ShaderMaterial).duplicate()
	ShaderParams.set_param(ring, &"radius", ring_radius)
	ring.position = Vector3.UP * ring_lift
	tower.add_child(ring)
	return ring

func _flash(ring: MeshInstance3D) -> void:
	var tween := ring.create_tween().set_ignore_time_scale()
	tween.tween_method(func(v: float) -> void: ShaderParams.set_param(ring, &"fade", v), 2.0, 1.0, flash_time)
