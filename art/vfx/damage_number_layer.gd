class_name DamageNumberLayer
extends Control
## Floating damage numbers over enemies and the commander, from a fixed pool of labels.
## Hits from the same tower on the same target within MERGE_TIME add up into one number.
## Heals add up per target and show as one "+N" every HEAL_TICK, counted from the first heal;
## if healing stops before the tick, the total still shows at the tick.
## Points a skill's ward soaked for the commander show in shield_color.
## Runs on pausable real time like the HP bars: not sped up at x2/x3, frozen while paused.

enum Kind { NORMAL, RESIST, IMMUNE, COMMANDER, HEAL, GOLD, SHIELD }

const GOLD_ICON := preload("res://art/icons/gold_icon.png")
const GOLD_ICON_SIZE := 22.0
const GOLD_ICON_GAP := 5.0
const GOLD_SCREEN_OFFSET := Vector2(30, -22)

const MAX_NUMBERS := 60
const MERGE_TIME := 0.2
const HEAL_TICK := 0.5
const LIFE := 0.8
## A heavy hit's number (DamageInfo.heavy_number): seconds it stays and its size against an ordinary one.
const HEAVY_LIFE := 2.0
const HEAVY_SCALE := 1.7
const RISE := 1.2
const JITTER := 0.3
const HEAD_OFFSET := Vector3(0, 2.0, 0)
const COLORS := {
	Kind.NORMAL: Color("#FFFFFF"),
	Kind.RESIST: Color("#C8C8C8"),
	Kind.IMMUNE: Color("#C8C8C8"),
	Kind.COMMANDER: Color("#E04545"),
	Kind.HEAL: Color("#9CFF6A"),
	Kind.GOLD: Color("#FFD65C"),
}

## Off when the player disables damage numbers in Settings.
@export var enabled := true
## Colour of the points a skill's ward soaked for the commander (see art/palette.md).
@export var shield_color := Color("#5AB8FF")

var _labels: Array[Label] = []
var _gold_icons: Array[TextureRect] = []
var _items: Array[Dictionary] = []  # one per label: world, born, amount, kind, key
var _merge: Dictionary = {}  # [target, tower] -> label index, while inside MERGE_TIME
var _last_hp: Dictionary = {}  # HealthComponent -> hp, to spot heals
var _heal_pending: Dictionary = {}  # target -> {amount, due}, healed since the last "+N"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var settings := LabelSettings.new()
	settings.font_size = 26
	settings.outline_size = 8
	settings.outline_color = Color(0, 0, 0, 1)
	for i in MAX_NUMBERS:
		var label := Label.new()
		label.label_settings = settings.duplicate()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_labels.append(label)
		var icon := TextureRect.new()
		icon.texture = GOLD_ICON
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2.ONE * GOLD_ICON_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.hide()
		label.add_child(icon)
		_gold_icons.append(icon)
		_items.append({})
	get_tree().node_added.connect(_on_node_added)
	EventBus.damage_immune.connect(_on_damage_immune)
	EventBus.ward_soaked.connect(_on_ward_soaked)
	EventBus.kill_gold_paid.connect(_on_kill_gold_paid)
	for h in get_tree().root.find_children("*", "HealthComponent", true, false):
		_on_node_added(h)


func _on_node_added(node: Node) -> void:
	var health := node as HealthComponent
	if health == null or health.damaged.is_connected(_on_damaged):
		return
	var owner_node := health.get_parent() as Node3D
	if owner_node == null or not (owner_node.is_in_group(&"enemy") or owner_node.is_in_group(&"commander") or owner_node is Enemy):
		return
	health.damaged.connect(_on_damaged.bind(owner_node))
	health.hp_changed.connect(_on_hp_changed.bind(health, owner_node))
	health.tree_exiting.connect(func() -> void: _last_hp.erase(health))
	# An enemy sets its wave-scaled HP in its own _ready, after this node entered the tree and without
	# hp_changed. A baseline taken now would be the scene default and make its first hit read as a heal.
	if owner_node.is_node_ready():
		_last_hp[health] = health.hp
	else:
		owner_node.ready.connect(func() -> void: _last_hp[health] = health.hp, CONNECT_ONE_SHOT)


func _on_damaged(amount: int, info: DamageInfo, target: Node3D) -> void:
	var kind := Kind.NORMAL
	if target.is_in_group(&"commander"):
		kind = Kind.COMMANDER
	elif info != null and info.resist < 1.0:
		kind = Kind.RESIST
	var tower: Node = info.source if info != null and info.source is Tower else null
	show_number(target, amount, kind, tower, info != null and info.heavy_number)


func _on_damage_immune(target: Node3D, _info: DamageInfo) -> void:
	show_number(target, 0, Kind.IMMUNE)


func _on_ward_soaked(target: Node3D, amount: int) -> void:
	if amount > 0:
		show_number(target, amount, Kind.SHIELD)


func _on_hp_changed(hp: int, _max_hp: int, health: HealthComponent, target: Node3D) -> void:
	var before: int = _last_hp.get(health, hp)
	_last_hp[health] = hp
	if hp <= before:
		return
	var pending: Dictionary = _heal_pending.get(target, {})
	if pending.is_empty():
		pending = {"amount": 0, "due": TimeManager.pausable_real_time + HEAL_TICK}
		_heal_pending[target] = pending
	pending.amount += hp - before


func _flush_heals(now: float) -> void:
	for target in _heal_pending.keys():
		var pending: Dictionary = _heal_pending[target]
		if not is_instance_valid(target):
			_heal_pending.erase(target)
		elif now >= pending.due:
			_heal_pending.erase(target)
			show_number(target, pending.amount, Kind.HEAL)


## Shows a number above target. Pass the tower as merge_source to add up its hits within MERGE_TIME.
## RESIST adds the "RESIST" tag; IMMUNE shows only the "IMMUNE" tag.
func show_number(target: Node3D, amount: int, kind: Kind = Kind.NORMAL, merge_source: Node = null, heavy := false) -> void:
	if not enabled or not is_instance_valid(target):
		return
	var now := TimeManager.pausable_real_time
	if merge_source != null:
		var key := [target, merge_source]
		var idx: int = _merge.get(key, -1)
		if idx >= 0 and _items[idx].get("key") == key and now - _items[idx].born_merge <= MERGE_TIME:
			_items[idx].amount += amount
			_items[idx].born_merge = now
			_items[idx].born = now
			_set_text(idx)
			return
	_spawn_number(target.global_position, amount, kind, now, [target, merge_source] if merge_source != null else null, heavy)


func _on_kill_gold_paid(amount: int, world_position: Vector3) -> void:
	if enabled and amount > 0:
		_spawn_number(world_position, amount, Kind.GOLD, TimeManager.pausable_real_time)


func _spawn_number(world_position: Vector3, amount: int, kind: Kind, now: float, key: Variant = null, heavy := false) -> void:
	var slot := _free_slot(now)
	var offset := Vector3(randf_range(-JITTER, JITTER), 0, randf_range(-JITTER, JITTER))
	_items[slot] = {
		"world": world_position + HEAD_OFFSET + offset,
		"born": now,
		"born_merge": now,
		"amount": amount,
		"kind": kind,
		"key": key,
		"life": HEAVY_LIFE if heavy else LIFE,
		"heavy": heavy,
	}
	if key != null:
		_merge[key] = slot
	_labels[slot].label_settings.font_color = shield_color if kind == Kind.SHIELD else COLORS[kind]
	_gold_icons[slot].visible = kind == Kind.GOLD
	_set_text(slot)
	_labels[slot].reset_size()


func active_count() -> int:
	var n := 0
	for item in _items:
		if not item.is_empty():
			n += 1
	return n


func _set_text(idx: int) -> void:
	var item: Dictionary = _items[idx]
	match item.kind:
		Kind.IMMUNE:
			_labels[idx].text = tr("fbk.immune")
		Kind.RESIST:
			_labels[idx].text = "%d %s" % [item.amount, tr("fbk.resist")]
		Kind.HEAL, Kind.GOLD:
			_labels[idx].text = "+%d" % item.amount
		_:
			_labels[idx].text = str(item.amount)


## A free label, or the oldest one when all 60 are in use (a heavy number is let go last).
func _free_slot(now: float) -> int:
	var oldest := 0
	var oldest_born := INF
	for i in _items.size():
		if _items[i].is_empty() or now - _items[i].born > float(_items[i].get("life", LIFE)):
			_release(i)
			return i
		var born: float = _items[i].born + (1000.0 if _items[i].get("heavy", false) else 0.0)
		if born < oldest_born:
			oldest_born = born
			oldest = i
	_release(oldest)
	return oldest


func _release(idx: int) -> void:
	var key = _items[idx].get("key")
	if key != null and _merge.get(key, -1) == idx:
		_merge.erase(key)
	_items[idx] = {}
	_labels[idx].visible = false


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var now := TimeManager.pausable_real_time
	_flush_heals(now)
	for i in _items.size():
		var item: Dictionary = _items[i]
		if item.is_empty():
			continue
		var t: float = (now - item.born) / float(item.get("life", LIFE))
		if t > 1.0:
			_release(i)
			continue
		var world: Vector3 = item.world + Vector3.UP * RISE * t * (0.5 if item.get("heavy", false) else 1.0)
		if cam == null or cam.is_position_behind(world):
			_labels[i].visible = false
			continue
		var label := _labels[i]
		label.position = cam.unproject_position(world) - label.size * 0.5
		if item.kind == Kind.GOLD:
			label.position += GOLD_SCREEN_OFFSET - Vector2((GOLD_ICON_SIZE + GOLD_ICON_GAP) * 0.5, 0)
			_gold_icons[i].position = Vector2(label.size.x + GOLD_ICON_GAP, (label.size.y - GOLD_ICON_SIZE) * 0.5)
		label.pivot_offset = label.size * 0.5
		label.scale = Vector2.ONE * (HEAVY_SCALE if item.get("heavy", false) else 1.0)
		label.modulate.a = 1.0 - maxf(0.0, t - 0.6) / 0.4
		label.visible = true
