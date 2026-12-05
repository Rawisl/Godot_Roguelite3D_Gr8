class_name HoverHighlight
extends Node
## Hover feedback: range ring on towers (plus an outline in Commander mode), a short info tooltip
## on enemies, and the hovered object handed to the occlusion fade so nothing hides it.

const OUTLINE_SHADER := preload("res://ui/world/outline.gdshader")
const SHADOW_PROXY_META := &"occlusion_shadow_proxy"
const ENEMY_TOOLTIP_DELAY := 0.3
const TOOLTIP_OFFSET := Vector2(20, 20)

var _outline: ShaderMaterial
var _outlined: Dictionary = {}  # MeshInstance3D -> material_overlay it had before
var _tooltip_target: Enemy = null
var _tooltip_at := 0.0
var _occlusion: OcclusionManager = null
var _mode: StringName = &"FRONTLINE"
## The arena overview used from inside the fortress quarter.
var _town_overview := false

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
	_outline = ShaderMaterial.new()
	_outline.shader = OUTLINE_SHADER
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selection.hovered_changed.connect(_on_hovered_changed)
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.town_state_changed.connect(_on_town_state_changed)

func _on_town_state_changed(_inside: bool, overview: bool) -> void:
	_town_overview = overview
	_on_hovered_changed(_selection.hovered if is_instance_valid(_selection.hovered) else null)

## Redraws the current hover so the outline follows the mode without moving the mouse.
func _on_mode_changed(mode: StringName) -> void:
	_mode = mode
	_on_hovered_changed(_selection.hovered if is_instance_valid(_selection.hovered) else null)

func _on_hovered_changed(node: Node) -> void:
	_clear_outline()
	_ring.hide_ring()
	_tooltip.visible = false
	_tooltip_target = null
	_bars.hovered = node
	_set_occlusion_target(node as Node3D)
	if node is Tower:
		var t := node as Tower
		if _mode == &"COMMANDER" or _town_overview:
			_add_outline(t)
		var attack_range := t.data.levels[t.level - 1].attack_range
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
	if TimeManager.real_time < _tooltip_at:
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

func _add_outline(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta(SHADOW_PROXY_META):
			continue
		_outlined[mi] = mi.material_overlay
		mi.material_overlay = _outline

func _clear_outline() -> void:
	for mi in _outlined:
		if is_instance_valid(mi):
			mi.material_overlay = _outlined[mi]
	_outlined.clear()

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
