class_name DamageNumberLayer
extends Control
## Floating damage numbers over enemies and the commander, from a fixed pool of labels.
## Hits on enemies that land close together on screen, one soon after another, add up into one number.
## Each hit added makes the number swell and settle, and the total drives its size and colour.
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
const HEAL_TICK := 0.5
const LIFE := 0.8
## A heavy hit's number (DamageInfo.heavy_number): seconds it stays and its size against an ordinary one.
const HEAVY_LIFE := 2.0
const HEAVY_SCALE := 1.7
const RISE := 1.2
## Labels are drawn this many times bigger and scaled down, so a grown number stays sharp.
const SUPERSAMPLE := 2.0
## Kinds that add up with nearby numbers of the same kind.
const MERGING_KINDS: Array[Kind] = [Kind.NORMAL, Kind.RESIST]
## Size a new number swells up from, against its own size.
const SPAWN_SCALE := 0.5
## Seconds between two white flashes of one number: hits landing faster must not strobe it.
const MIN_FLASH_GAP := 1.0 / 3.0
## Steps in drawing order between a plain total and a fully grown one.
const Z_STEPS := 10
## When all labels are in use, a heavy number counts as this many seconds younger.
const HEAVY_KEEP := 1000.0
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
@export var font_size := 28
@export var outline_size := 9

@export_group("Merge")
## Screen pixels between a hit and a shown number for the two to add up.
@export var merge_radius := 70.0
## Seconds after the last hit during which a number still takes another one.
@export var merge_window := 0.5
## Seconds from its first hit after which a number stops growing and floats off.
@export var merge_max_time := 1.2

@export_group("Growth")
## A number is plain up to one normal attack of the commander, and reaches full size and the last
## colour at this many of them (16 = 1600%).
@export var full_growth_attacks := 16.0
@export var max_scale := 2.0
## Colour of a damage number from one normal attack to full growth (see art/palette.md).
@export var damage_ramp: Gradient = preload("res://art/materials/damage_number_ramp.tres")

@export_group("Pop")
## How far past its size a number swells when it appears and each time a hit is added.
@export var spawn_pop := 1.15
@export var merge_pop := 1.35
@export var swell_time := 0.06
@export var settle_time := 0.15
## Seconds the white flash of an added hit takes to fade.
@export var flash_time := 0.12


## One number on screen.
class FloatingNumber:
	var world := Vector3.ZERO  # where it floats up from
	var kind := Kind.NORMAL
	var target_id := 0
	var amount := 0
	var attack := 1.0  # one normal attack of the commander, where growth starts
	var first := 0.0  # when it appeared
	var born := 0.0  # the last hit added
	var life := LIFE
	var heavy := false
	var lift := 0.0  # metres already risen when the last hit was added
	var pop := 1.0  # how far past its size it swells
	var pop_from := 1.0
	var flash_at := -INF


var _labels: Array[Label] = []
var _gold_icons: Array[TextureRect] = []
var _outlines: Array[Control] = []  # the dark edge of each label, on a draw layer of its own (_stack)
var _items: Array[FloatingNumber] = []  # one per label, null while the label is free
var _last_hp: Dictionary = {}  # HealthComponent -> hp, to spot heals
var _heal_pending: Dictionary = {}  # target -> {amount, due}, healed since the last "+N"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var settings := LabelSettings.new()
	settings.font_size = roundi(font_size * SUPERSAMPLE)
	for i in MAX_NUMBERS:
		var label := Label.new()
		label.label_settings = settings.duplicate()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_labels.append(label)
		var outline := Control.new()
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outline.z_as_relative = false
		outline.draw.connect(_draw_outline.bind(label, outline))
		label.add_child(outline)
		_outlines.append(outline)
		var icon := TextureRect.new()
		icon.texture = GOLD_ICON
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2.ONE * GOLD_ICON_SIZE * SUPERSAMPLE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.hide()
		label.add_child(icon)
		_gold_icons.append(icon)
		_items.append(null)
	add_to_group(ShaderWarmup.UI_GROUP)
	get_tree().node_added.connect(_on_node_added)
	EventBus.damage_immune.connect(_on_damage_immune)
	EventBus.ward_soaked.connect(_on_ward_soaked)
	EventBus.kill_gold_paid.connect(_on_kill_gold_paid)
	for h in get_tree().root.find_children("*", "HealthComponent", true, false):
		_on_node_added(h)


## Draws every digit once behind the loading card: drawing them the first time takes longer than a frame has.
func warm_up() -> void:
	_labels[0].text = "+0123456789"
	_outlines[0].queue_redraw()
	_labels[0].show()


func end_warm_up() -> void:
	if _items[0] == null:
		_labels[0].hide()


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
	show_number(target, amount, kind, info != null and info.heavy_number)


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


## Shows a number above target, or adds it to a number of the same kind already close by.
## RESIST adds the "RESIST" tag; IMMUNE shows only the "IMMUNE" tag.
func show_number(target: Node3D, amount: int, kind: Kind = Kind.NORMAL, heavy := false) -> void:
	if not enabled or not is_instance_valid(target):
		return
	var now := TimeManager.pausable_real_time
	var idx := _find_merge(target, kind, now)
	if idx >= 0:
		_add_to_number(idx, amount, now, heavy)
		return
	_spawn_number(target.global_position, amount, kind, now, target.get_instance_id(), heavy)


## The label a new hit on target adds to, or -1. The nearest one wins; a number already on the same
## target counts as nearest.
func _find_merge(target: Node3D, kind: Kind, now: float) -> int:
	if not kind in MERGING_KINDS:
		return -1
	var cam := get_viewport().get_camera_3d()
	var head := target.global_position + HEAD_OFFSET
	var can_measure := cam != null and not cam.is_position_behind(head)
	var head_on_screen := cam.unproject_position(head) if can_measure else Vector2.ZERO
	var best := -1
	var best_distance := merge_radius
	for i in _items.size():
		var item := _items[i]
		if item == null or item.kind != kind:
			continue
		if now - item.born > merge_window or now - item.first > merge_max_time:
			continue
		if item.target_id == target.get_instance_id():
			return i
		if not can_measure or cam.is_position_behind(item.world):
			continue
		var distance := head_on_screen.distance_to(cam.unproject_position(item.world))
		if distance <= best_distance:
			best_distance = distance
			best = i
	return best


func _add_to_number(idx: int, amount: int, now: float, heavy: bool) -> void:
	var item := _items[idx]
	# The float restarts from the height already reached, so the number never jumps back down.
	item.lift = _lift(item, now)
	item.pop_from = _scale_of(item, now)
	item.amount += amount
	item.born = now
	item.pop = merge_pop
	if GameState.get_setting(&"reduce_flash", false) != true and now - item.flash_at >= MIN_FLASH_GAP:
		item.flash_at = now
	if heavy:
		item.heavy = true
		item.life = HEAVY_LIFE
	_set_text(idx)


func _on_kill_gold_paid(amount: int, world_position: Vector3) -> void:
	if enabled and amount > 0:
		_spawn_number(world_position, amount, Kind.GOLD, TimeManager.pausable_real_time)


func _spawn_number(world_position: Vector3, amount: int, kind: Kind, now: float, target_id := 0, heavy := false) -> void:
	var slot := _free_slot(now)
	var offset := Vector3(randf_range(-JITTER, JITTER), 0, randf_range(-JITTER, JITTER))
	var item := FloatingNumber.new()
	item.world = world_position + HEAD_OFFSET + offset
	item.kind = kind
	item.target_id = target_id
	item.amount = amount
	item.attack = _normal_attack_damage()
	item.first = now
	item.born = now
	item.life = HEAVY_LIFE if heavy else LIFE
	item.heavy = heavy
	item.pop = spawn_pop
	item.pop_from = SPAWN_SCALE
	_items[slot] = item
	_labels[slot].label_settings.font_color = _color_of(item, now)
	_gold_icons[slot].visible = kind == Kind.GOLD
	_set_text(slot)


## Damage of the commander's plain sword hit at the current level and weapon. Skill bonuses are left
## out, so a hit they strengthen still shows bigger than a plain one.
func _normal_attack_damage() -> float:
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander == null or not commander.has_method(&"get_sword_raw_damage"):
		return DamageInfo.skill_base_damage(commander)
	var raw: float = commander.call(&"get_sword_raw_damage")
	return raw * (1.0 + float(commander.call(&"get_weapon_dealt_bonus")))


## 0 up to one normal attack, 1 at full_growth_attacks. Logarithmic: the first hits added change a
## number the most.
func _ramp(item: FloatingNumber) -> float:
	var attacks := item.amount / maxf(item.attack, 1.0)
	if attacks <= 1.0:
		return 0.0
	return minf(log(attacks) / log(full_growth_attacks), 1.0)


## Metres the number has floated up: nearly still while hits keep coming, then faster.
func _lift(item: FloatingNumber, now: float) -> float:
	var t := (now - item.born) / item.life
	return item.lift + RISE * t * t * (0.5 if item.heavy else 1.0)


## Swells to its pop size, dips just under its own size, then rests there.
func _scale_of(item: FloatingNumber, now: float) -> float:
	var size_now := 1.0
	if item.kind in MERGING_KINDS:
		size_now = lerpf(1.0, max_scale, _ramp(item))
	if item.heavy:
		size_now = maxf(size_now, HEAVY_SCALE)
	var age := now - item.born
	if age < swell_time:
		return lerpf(item.pop_from, size_now * item.pop, age / swell_time)
	var settle := minf((age - swell_time) / settle_time, 1.0)
	return size_now * (1.0 + (item.pop - 1.0) * (1.0 - settle) * cos(settle * PI * 1.5))


func _color_of(item: FloatingNumber, now: float) -> Color:
	if item.kind == Kind.SHIELD:
		return shield_color
	if item.kind != Kind.NORMAL:
		return COLORS[item.kind]
	var color := damage_ramp.sample(_ramp(item))
	var since_flash := now - item.flash_at
	if since_flash >= flash_time:
		return color
	return Color.WHITE.lerp(color, since_flash / flash_time)


func active_count() -> int:
	return _items.size() - _items.count(null)


func _set_text(idx: int) -> void:
	var item := _items[idx]
	match item.kind:
		Kind.IMMUNE:
			_labels[idx].text = tr("fbk.immune")
		Kind.RESIST:
			_labels[idx].text = "%d %s" % [item.amount, tr("fbk.resist")]
		Kind.HEAL, Kind.GOLD:
			_labels[idx].text = "+%d" % item.amount
		_:
			_labels[idx].text = str(item.amount)
	_labels[idx].reset_size()
	_outlines[idx].queue_redraw()


func _draw_outline(label: Label, outline: Control) -> void:
	var font := label.get_theme_font(&"font")
	var px := label.label_settings.font_size
	outline.draw_string_outline(font, Vector2(0.0, font.get_ascent(px)), label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			roundi(outline_size * SUPERSAMPLE), Color.BLACK)


## Puts the shown numbers on draw layers. Digits and their edges come from two pictures, so a number drawn by itself
## costs two draw calls; on one layer all the edges are drawn at once and then all the digits. A number that covers
## another goes a layer higher, so it still hides what is under it. order: the numbers, the lowest first.
func _stack(order: Array[int]) -> void:
	var rects: Array[Rect2] = []
	var layers := PackedInt32Array()
	for i in order:
		var label := _labels[i]
		var shown := label.size * label.scale + Vector2.ONE * outline_size
		var rect := Rect2(label.position + (label.size - shown) * 0.5, shown)
		var layer := 0
		for below in rects.size():
			if layers[below] >= layer and rects[below].intersects(rect):
				layer = layers[below] + 1
		rects.append(rect)
		layers.append(layer)
		_outlines[i].z_index = layer * 2
		label.z_index = layer * 2 + 1


## A free label, or the oldest one when all are in use (a heavy number is let go last).
func _free_slot(now: float) -> int:
	var oldest := 0
	var oldest_born := INF
	for i in _items.size():
		var item := _items[i]
		if item == null or now - item.born > item.life:
			_release(i)
			return i
		var born := item.born + (HEAVY_KEEP if item.heavy else 0.0)
		if born < oldest_born:
			oldest_born = born
			oldest = i
	_release(oldest)
	return oldest


func _release(idx: int) -> void:
	_items[idx] = null
	_labels[idx].visible = false


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var now := TimeManager.pausable_real_time
	_flush_heals(now)
	# Bigger totals draw over smaller ones.
	var steps: Array[Array] = []
	steps.resize(Z_STEPS + 1)
	for i in _items.size():
		var item := _items[i]
		if item == null:
			continue
		var t := (now - item.born) / item.life
		if t > 1.0:
			_release(i)
			continue
		var world := item.world + Vector3.UP * _lift(item, now)
		if cam == null or cam.is_position_behind(world):
			_labels[i].visible = false
			continue
		var label := _labels[i]
		label.position = cam.unproject_position(world) - label.size * 0.5
		if item.kind == Kind.GOLD:
			label.position += GOLD_SCREEN_OFFSET - Vector2((GOLD_ICON_SIZE + GOLD_ICON_GAP) * 0.5, 0)
			_gold_icons[i].position = Vector2(label.size.x + GOLD_ICON_GAP * SUPERSAMPLE, (label.size.y - GOLD_ICON_SIZE * SUPERSAMPLE) * 0.5)
		label.pivot_offset = label.size * 0.5
		label.scale = Vector2.ONE * _scale_of(item, now) / SUPERSAMPLE
		steps[roundi(_ramp(item) * Z_STEPS) if item.kind in MERGING_KINDS else 0].append(i)
		var color := _color_of(item, now)
		if label.label_settings.font_color != color:
			label.label_settings.font_color = color
		label.modulate.a = 1.0 - maxf(0.0, t - 0.6) / 0.4
		label.visible = true
	var order: Array[int] = []
	for step in steps:
		order.append_array(step)
	_stack(order)
