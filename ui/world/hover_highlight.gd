class_name HoverHighlight
extends Node
## Hover feedback: range ring on towers, a short info tooltip
## on enemies, and the hovered object handed to the occlusion fade so nothing hides it. It also
## hosts AllRangeRings, the rings of every tower shown while show_ranges is held.

const ENEMY_TOOLTIP_DELAY := 0.3
const TOOLTIP_OFFSET := Vector2(20, 20)

var _tooltip_target: Enemy = null
var _tooltip_at := 0.0
var _occlusion: OcclusionManager = null

@onready var _selection: SelectionController = %SelectionController
@onready var _ring: RangeRing = %HoverRing
@onready var _tooltip: Control = %EnemyTooltip
@onready var _name_label: Label = %HoverName
@onready var _health_label: Label = %HoverHealth
@onready var _health_bar: ProgressBar = %HoverHealthBar
@onready var _tooltip_text: Label = %TooltipText
@onready var _bars: EnemyBarLayer = %EnemyBarLayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selection.hovered_changed.connect(_on_hovered_changed)
	var all_ranges := AllRangeRings.new()
	all_ranges.name = "AllRangeRings"
	add_child(all_ranges)

func _on_hovered_changed(node: Node) -> void:
	_ring.hide_ring()
	_tooltip.visible = false
	_tooltip_target = null
	_bars.hovered = node
	_set_occlusion_target(node as Node3D)
	if node is Tower:
		var t := node as Tower
		var attack_range := t.get_attack_range()
		if attack_range > 0.0:
			_ring.show_at(t.global_position, attack_range, false, null, t.data.min_range)
	elif node is Enemy:
		_tooltip_target = node as Enemy
		_tooltip_at = TimeManager.real_time + ENEMY_TOOLTIP_DELAY

## Real time, so the delay is the same at x1, x2 and x3.
func _process(_delta: float) -> void:
	if not is_instance_valid(_tooltip_target) or _tooltip_target.is_dead:
		_tooltip.visible = false
		_tooltip_target = null
		return
	# Nothing to read off a pair of eyes in the dark.
	if TimeManager.real_time < _tooltip_at or not Enemy.is_seen(_tooltip_target):
		_tooltip.visible = false
		return
	var e := _tooltip_target
	_name_label.text = tr(e.data.display_name_key)
	_health_label.text = UiFormat.tr_fmt(&"panel.tower.hp", {"value": e.health.hp, "max": e.health.max_hp})
	_health_bar.max_value = maxi(e.health.max_hp, 1)
	_health_bar.value = e.health.hp
	_tooltip_text.text = UiFormat.tr_fmt(&"hover.enemy.target", {"target": _target_name(e.current_target)})
	_tooltip.reset_size()
	var viewport := _tooltip.get_viewport()
	var mouse := viewport.get_mouse_position()
	var bounds := viewport.get_visible_rect().grow(-8.0)
	var pos := mouse + TOOLTIP_OFFSET
	if pos.x + _tooltip.size.x > bounds.end.x:
		pos.x = mouse.x - TOOLTIP_OFFSET.x - _tooltip.size.x
	if pos.y + _tooltip.size.y > bounds.end.y:
		pos.y = mouse.y - TOOLTIP_OFFSET.y - _tooltip.size.y
	_tooltip.position = pos.clamp(bounds.position, (bounds.end - _tooltip.size).max(bounds.position))
	_tooltip.visible = true

func _set_occlusion_target(target: Node3D) -> void:
	if not is_instance_valid(_occlusion):
		var scene := get_tree().current_scene
		if scene != null:
			_occlusion = scene.find_child("OcclusionManager", true, false) as OcclusionManager
	if _occlusion != null:
		_occlusion.set_hover_target(target)

func _target_name(target: Variant) -> String:
	if not is_instance_valid(target):
		return tr(&"hover.target.none")
	if target is Tower:
		return tr((target as Tower).data.display_name)
	if target.is_in_group(&"commander"):
		return tr(&"hud.commander")
	return tr(&"hud.fortress")
