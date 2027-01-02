class_name TowerBuffFxManager
extends Node
## Ground rings under the towers that a tower card buffs: Trong thuong (purple), Ten Set (violet blue),
## Ten Chi Diem (gold) and Cu Tien (green) under Arrow towers, Bang gia (ice blue), Phao Laser (orange),
## Phao Trong Truong (violet) and Dan Khoi (pale grey)
## under Cannon towers. Each card of a type has its own radius, one outside the other. A ring appears when the card is picked or when a
## tower of that type is built, and flashes once on the pick. The ring is a child of its tower, so
## it goes away with it. Nothing is added to the tower scenes.
##
## In co-op a card another player takes is not picked here: the run tells of it (follow_cards).

const GROUP := &"tower_buff_fx"

const RING_MATERIALS := {
	TowerCards.WOUND: preload("res://art/materials/tower_buff_wound.tres"),
	TowerCards.FROST: preload("res://art/materials/tower_buff_frost.tres"),
	TowerCards.CHAIN: preload("res://art/materials/tower_buff_chain.tres"),
	TowerCards.LASER: preload("res://art/materials/tower_buff_laser.tres"),
	TowerCards.MARK: preload("res://art/materials/tower_buff_mark.tres"),
	TowerCards.GIANT: preload("res://art/materials/tower_buff_giant.tres"),
	TowerCards.GRAVITY: preload("res://art/materials/tower_buff_gravity.tres"),
	TowerCards.SMOKE: preload("res://art/materials/tower_buff_smoke.tres"),
}
## Tower type each card buffs.
const CARD_TOWER := {
	TowerCards.WOUND: &"arrow", TowerCards.CHAIN: &"arrow",
	TowerCards.MARK: &"arrow", TowerCards.GIANT: &"arrow",
	TowerCards.FROST: &"cannon", TowerCards.LASER: &"cannon", TowerCards.GRAVITY: &"cannon",
	TowerCards.SMOKE: &"cannon",
}
## Metres between the rings of two cards under one tower.
const RING_GAP := 0.35

## Radius of the ring in metres.
@export var ring_radius := 1.8
## Height above the tower base, enough to show over the floor and the wall top.
@export var ring_lift := 0.08
## Seconds the ring flashes after a pick.
@export var flash_time := 0.5

var _rings: Dictionary = {}  # Tower -> {card: MeshInstance3D}

func _ready() -> void:
	add_to_group(GROUP)
	EventBus.tower_built.connect(_refresh.unbind(2))
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.run_started.connect(_refresh)

func _on_reward_picked(card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
	_refresh()
	_flash_card(card_id)

## The card levels of the run have changed without a pick on this machine: the rings follow them, and those of the
## raised cards flash as on a pick.
func follow_cards(raised: Array[StringName]) -> void:
	_refresh()
	for card in raised:
		_flash_card(card)

func _flash_card(card_id: StringName) -> void:
	for tower in _rings:
		if is_instance_valid(tower) and _rings[tower].has(card_id):
			_flash(_rings[tower][card_id])

func _refresh() -> void:
	for tower in _rings.keys():
		if not is_instance_valid(tower):
			_rings.erase(tower)
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or tower.data == null:
			continue
		var held: Dictionary = _rings.get(tower, {})
		var place := 0
		for card: StringName in CARD_TOWER:
			if CARD_TOWER[card] != tower.data.id:
				continue
			var wanted := TowerCards.card_level(get_tree(), card) > 0
			if wanted and not held.has(card):
				held[card] = _make_ring(tower, card, ring_radius + RING_GAP * place)
			elif not wanted and held.has(card):
				held[card].queue_free()
				held.erase(card)
			place += 1
		if held.is_empty():
			_rings.erase(tower)
		else:
			_rings[tower] = held

func has_ring(tower: Tower) -> bool:
	return _rings.has(tower)

func _make_ring(tower: Tower, card: StringName, radius: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = "BuffRing"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (radius + 1.0)
	ring.mesh = plane
	ring.material_override = (RING_MATERIALS[card] as ShaderMaterial).duplicate()
	ShaderParams.set_param(ring, &"radius", radius)
	ring.position = Vector3.UP * ring_lift
	tower.add_child(ring)
	return ring

func _flash(ring: MeshInstance3D) -> void:
	var tween := ring.create_tween().set_ignore_time_scale()
	tween.tween_method(func(v: float) -> void: ShaderParams.set_param(ring, &"fade", v), 2.0, 1.0, flash_time)
