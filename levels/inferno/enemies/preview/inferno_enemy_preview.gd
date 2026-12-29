extends Node3D
## Every new monster of the Inferno, one at a time, on the map, fighting the real commander. Run
## this scene with F6. Arrows or the list change monster, T switches between the fox fighting on its
## own and you playing it, E between ordinary and elite, Enter starts the fight again, 0 lines the whole
## roster up.
## In here the units hunt the commander, so the fight comes to you. The commander and the Fortress
## are healed when they run low.

const LEVEL := "res://levels/inferno/inferno_level.tscn"
const Stones := preload("res://levels/inferno/siege_stones.gd")
const COMMANDER := preload("res://levels/cave/enemies/preview/preview_commander.tscn")
const UNITS := "res://levels/inferno/enemies/units/%s.tscn"
const ARROW := preload("res://entities/tower/arrow.tscn")
const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const FX: Array[String] = [
	"res://entities/projectile/projectile_pool.tscn",
	"res://art/vfx/telegraph_fx_manager.gd",
	"res://art/vfx/hit_fx_manager.gd",
	"res://art/vfx/hit_reaction_manager.gd",
	"res://art/vfx/immune_fx_manager.gd",
	"res://art/vfx/weapon_fx_manager.gd",
	"res://art/vfx/skill_fx_manager.gd",
	"res://art/vfx/enemy_explosion_fx_manager.tscn",
]
const DAMAGE_NUMBERS := preload("res://art/vfx/damage_number_layer.gd")
## Open ground between the two trenches, and beside the southern stone thrower.
const HOME := Vector3(-4.0, 0.0, 0.0)
const WALL_HOME := Vector3(-11.0, 0.0, 0.0)
const THROWER_HOME := Vector3(-3.0, 0.0, 8.5)
const SWORD_DISTANCE := 2.6
const RESTART_AFTER := 4.0
## Seconds into the fight at which the bench lobs the thrower's stone at the basalt golem.
const STONE_AFTER := 7.0
## The camera's "right" and "toward the viewer" on the ground, for the line-up.
const RIGHT := Vector3(0.829, 0.0, 0.559)
const NEAR := Vector3(-0.559, 0.0, 0.829)

## The line-up, front row first: [unit, name under it].
const LINEUP: Array = [
	[["fire_slime", "Slime lửa"], ["cinder_spider", "Nhện than"], ["cinder_beetle", "Bọ than"],
		["ember_wasp", "Ong lửa"], ["spore_fiend", "Nấm bào tử"]],
	[["ash_wolf", "Sói tro"], ["magma_crab", "Cua magma"], ["ember_golem", "Golem than hồng"],
		["crimson_elemental", "Elemental đỏ"], ["flame_elemental", "Elemental vàng"]],
	[["fire_golem", "Golem lò"], ["lava_elemental", "Chiến binh dung nham"], ["basalt_golem", "Golem bazan"]],
]
## Each entry: title, how it fights and how to beat it, units as [scene, offset from home]. On its
## own the fox waits at home; with "chase" it runs at the nearest monster. "elite" is what the elite adds,
## and "elite_units" its fight, [scene, offset, true for an ordinary one].
const ROSTER: Array[Dictionary] = [
	{"title": "Slime lửa", "text": "NHẬP KHỐI: hai con chạm nhau thì con nhỏ lao vào con lớn, máu cộng dồn, to dần (tối đa 4 con thành 1).\nKhắc chế: hạ trước khi chúng gặp nhau.",
		"elite": "TÁCH ĐÔI: chết thì vỡ thành 2 slime thường. Nó luôn là con nuốt, không bị con khác nuốt.\nKhắc chế: dọn hai con nhỏ trước khi chúng nhập lại.",
		"units": [["fire_slime", Vector3(8, 0, -3)], ["fire_slime", Vector3(9, 0, -1)], ["fire_slime", Vector3(9, 0, 1)], ["fire_slime", Vector3(8, 0, 3)], ["fire_slime", Vector3(11, 0, 0)]]},
	{"title": "Nhện than", "text": "TƠ DUNG NHAM: đi cặp, kéo sợi tơ (lúc đầu nguội, chưa bỏng) rồi đứng hai bên cáo, đổi chỗ cho tơ quét qua.\nKhắc chế: lướt (Space) xuyên qua, hoặc giết một con là đứt.",
		"elite": "MA TRẬN TƠ: đi đôi thì giăng cả một tấm lưới giữa hai con; đi một mình vẫn có tấm lưới nhỏ dưới chân. Bỏng y như tơ thường.\nKhắc chế: lướt ra khỏi lưới; giết một con thì lưới lớn tan, con còn lại dệt lưới nhỏ.",
		"elite_units": [["cinder_spider", Vector3(8, 0, -3)], ["cinder_spider", Vector3(8, 0, 1)], ["cinder_spider", Vector3(14, 0, 7)]],
		"units": [["cinder_spider", Vector3(8, 0, -3)], ["cinder_spider", Vector3(8, 0, 3)]]},
	{"title": "Bọ than", "text": "LĂN XỈ: gom một quả cầu xỉ rồi đẩy về thành, tới nơi thì nổ.\nKhắc chế: chém vào quả cầu, nó lăn ngược lại cán qua quái và nổ. Giết bọ thì cầu tự vỡ.",
		"elite": "CẦU LỚN: cầu xỉ to gấp rưỡi, lăn tới đâu đất cháy tới đó.\nKhắc chế: chém vào cầu; nó cán và nổ rộng hơn, quét cả đám quái.",
		"units": [["cinder_beetle", Vector3(9, 0, -2)], ["cinder_beetle", Vector3(10, 0, 3)]], "home": Vector3(-7, 0, 0)},
	{"title": "Ong lửa", "text": "BỔ NHÀO: lượn vòng, khoá một đường thẳng (vạch đỏ) rồi lao chích. Trượt thì bay lên đánh lại; chỉ khi đâm trúng tường, vật cản mới cắm ngòi, choáng và ăn thêm 50% sát thương.\nKhắc chế: né, hoặc đứng trước vật cản dụ nó lao vào.",
		"elite": "NỌC ĐỘC: bổ trúng thì cáo dính độc, mất máu từ từ trong 5 giây. Trúng lại thì tính giờ lại, không cộng dồn.\nKhắc chế: né cú bổ như thường.",
		"units": [["ember_wasp", Vector3(6, 0, -2)], ["ember_wasp", Vector3(7, 0, 3)]]},
	{"title": "Sói tro", "text": "PHÂN THÂN TRO: hú ra hai bóng tro, cả ba chạy vòng rồi lần lượt vồ. Chỉ sói thật để lại dấu chân lửa. Đánh trúng sói thật thì nó loạng choạng và ăn thêm sát thương; đánh trúng bóng thì tro nổ, mù màn hình.\nKhắc chế: nhìn dấu chân rồi mới ra đòn.",
		"elite": "TRU GỌI BẦY: quái đang bị khiêu khích (Q) bỏ cáo chạy về phía sói, và 2 sói tro thường nhập bọn.\nKhắc chế: đánh cho nó loạng choạng lúc đang tru, hoặc đợi nó tru xong mới bấm Q. Bấm T để tự chơi rồi thử Q.",
		"elite_units": [["ash_wolf", Vector3(9, 0, 0)], ["fire_slime", Vector3(5, 0, -3), true], ["fire_slime", Vector3(5, 0, 3), true], ["cinder_beetle", Vector3(6, 0, 1), true]],
		"units": [["ash_wolf", Vector3(7, 0, 0)]]},
	{"title": "Nấm bào tử", "text": "PHUN NHỰA: hít vào rồi quăng một cục nhựa to, đón đầu hướng cáo đang chạy, bay nhanh. Dính phải thì bị KHOÁ KỸ NĂNG 4 giây.\nKhắc chế: LƯỚT ra khỏi vòng (đi bộ không kịp), rồi áp vào đánh lúc nó đang lấy hơi.",
		"elite": "NHỰA NẢY: cục nhựa nổ xong nảy thêm một lần, 4 mét theo hướng bay.\nKhắc chế: lướt ngang, đừng lùi thẳng.",
		"units": [["spore_fiend", Vector3(6, 0, 0)]], "chase": true},
	{"title": "Cua magma", "text": "KẸP: chồm lên, lao theo vạch đỏ và kẹp giữ cáo, bóp liên tục.\nKhắc chế: gây đủ sát thương lên nó thì nó nhả ra (choáng cũng nhả).",
		"elite": "QUĂNG: kẹp tới cùng thì ném cáo đi 5 mét, chỗ rơi bốc cháy.\nKhắc chế: gây đủ sát thương để nó nhả sớm; lỡ bị ném thì rời vòng đỏ ngay.",
		"units": [["magma_crab", Vector3(6, 0, 0)]]},
	{"title": "Golem than hồng", "text": "PHÓNG TAY: hai nắm đấm bay ra theo đường cong rồi vòng về. Lúc mất tay nó ăn gấp đôi sát thương.\nKhắc chế: né cả lượt đi lẫn lượt về, rồi áp vào đánh.",
		"elite": "ĐẤM CẮM ĐẤT: hai nắm đấm cắm xuống cuối đường, 1 giây sau nổ rồi mới bay về.\nKhắc chế: tránh hai vòng đỏ và áp vào; nó mất tay lâu hơn.",
		"units": [["ember_golem", Vector3(7, 0, 0)]]},
	{"title": "Elemental đỏ", "text": "LAO NỆN: co người lại rồi phóng tới chỗ cáo sắp chạy tới, nện hai tay (vòng cảnh báo). HÚT THAN: quái chết gần nó thì nó to lên, hồi máu, đánh đau và lao dày hơn (tối đa 5 lần).\nKhắc chế: LƯỚT lúc thấy vòng đỏ; giết nó trước, hoặc kéo trận đánh ra xa.",
		"elite": "NỆN ĐÔI: hút đủ 3 lần than thì lao nện hai cú liền.\nKhắc chế: giết sớm, đừng để nó ăn no; giữ một cú lướt cho lần sau.",
		"units": [["crimson_elemental", Vector3(9, 0, 0)], ["fire_slime", Vector3(6, 0, -3)], ["cinder_spider", Vector3(6, 0, -1)], ["cinder_spider", Vector3(6, 0, 1)], ["fire_slime", Vector3(6, 0, 3)]]},
	{"title": "Elemental vàng", "text": "TIẾP LỬA: đứng sau, ném lửa lên đồng đội: chúng chạy nhanh hơn và đánh đau hơn. CẦU LỬA: ba quả quay quanh người, lần lượt bắn đón đầu cáo; lại gần lúc còn cầu thì bị bỏng.\nKhắc chế: đổi hướng né từng quả, đợi nó bắn hết rồi áp vào; hoặc khiêu khích (Q).",
		"elite": "TIẾP LỬA BA: châm lửa cho 3 đồng đội một lúc.\nKhắc chế: hạ nó thì lửa trên cả ba tắt luôn.",
		"units": [["flame_elemental", Vector3(11, 0, 0)], ["cinder_beetle", Vector3(7, 0, -2)], ["magma_crab", Vector3(7, 0, 2)]]},
	{"title": "Golem lò", "text": "KHE NỨT DUNG NHAM: đấm hai tay xuống đất, một khe nứt chạy theo vạch đỏ và còn cháy vài giây. Đấm xong hai tay kẹt trong đất, ăn thêm 50% sát thương.\nKhắc chế: bước ngang khỏi vạch rồi đánh lúc nó kẹt.",
		"elite": "KHE NỨT CHẺ BA: khe nứt chẻ thành ba nhánh về phía cáo.\nKhắc chế: đứng vào kẽ giữa hai nhánh; tay nó kẹt lâu hơn hẳn.",
		"units": [["fire_golem", Vector3(9, 0, 0)]]},
	{"title": "Chiến binh dung nham", "text": "ĐẤU TRƯỜNG: gầm thách đấu, dựng vòng lửa nhốt cáo với nó trong 9 giây (không về cứu thành được), rồi đánh chuỗi ba đòn.\nKhắc chế: né từng đòn; hạ được nó thì vòng lửa tắt ngay.",
		"elite": "VÒNG LỬA KHÉP: đấu trường co dần, và sau ba đòn có thêm cú bổ thứ tư rất rộng.\nKhắc chế: giữ cú lướt cho cú cuối; hạ nó là vòng tắt.",
		"units": [["lava_elemental", Vector3(5, 0, 0)], ["cinder_beetle", Vector3(11, 0, 2)]]},
	{"title": "Golem bazan", "text": "CÒN GIÁP: chỉ ăn 20% sát thương; đập, cuộn tròn lăn, nhảy dậm. VỠ GIÁP (đá máy bắn đá): đỏ rực, nhanh hơn; hai cú móc, xoay đá rồi ném để lại vũng dung nham.\nTự diễn: đá rơi sau vài giây. Tự chơi (T): lại máy bắn đá, bấm E rồi bắn.",
		"elite": "VĂNG GIÁP: vỡ giáp thì sáu mảnh bắn ra quanh nó, rơi đâu cháy đó.\nKhắc chế: phá giáp bằng máy bắn đá từ xa, hoặc đứng sát chân nó.",
		"units": [["basalt_golem", Vector3(8, 0, 0)]], "home": THROWER_HOME, "stone": true},
]

var index := 0
var auto := true
## Every monster of a fight comes out elite, as the wave spawner would make it.
var elite := false

var _level: Node3D
var _units: Node3D
var _commander: CharacterBody3D
var _label := Label.new()
var _title := Label.new()
var _list := VBoxContainer.new()
var _buttons: Array[Button] = []
var _lineup := false
var _lineup_camera: Camera3D
var _home := HOME
var _clock := 0.0
var _empty_for := 0.0
var _swing_left := 0.0
var _stone_due := false


func _ready() -> void:
	_level = (load(LEVEL) as PackedScene).instantiate() as Node3D
	add_child(_level)
	for path in FX:
		var resource := load(path)
		var node: Node
		if resource is PackedScene:
			node = (resource as PackedScene).instantiate()
		else:
			node = (resource as GDScript).new()
		add_child(node)
	_add_damage_numbers()
	_units = Node3D.new()
	_units.name = "Units"
	add_child(_units)
	_commander = COMMANDER.instantiate() as CharacterBody3D
	add_child(_commander)
	_commander.global_position = HOME
	_lineup_camera = Camera3D.new()
	_lineup_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_lineup_camera.size = 22.0
	add_child(_lineup_camera)
	_build_ui()
	show_entry(0)


func _add_damage_numbers() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var numbers := Control.new()
	numbers.set_anchors_preset(Control.PRESET_FULL_RECT)
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numbers.set_script(DAMAGE_NUMBERS)
	layer.add_child(numbers)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	panel.add_child(_list)
	for i in ROSTER.size():
		_add_button("%d. %s" % [i + 1, ROSTER[i].title], show_entry.bind(i))
	_add_button("0. Cả đội đứng hàng", show_lineup)
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(bottom)
	var rows := VBoxContainer.new()
	bottom.add_child(rows)
	_title.add_theme_font_size_override(&"font_size", 24)
	_title.add_theme_color_override(&"font_color", Color(1.0, 0.72, 0.35))
	rows.add_child(_title)
	_label.add_theme_font_size_override(&"font_size", 18)
	rows.add_child(_label)


func _add_button(text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Space is the dodge: a focused button would take it.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	_list.add_child(button)
	_buttons.append(button)


## Clears the field and sets up the fight of entry.
func show_entry(entry: int) -> void:
	index = wrapi(entry, 0, ROSTER.size())
	var row := ROSTER[index]
	_clear()
	_lineup = false
	_home = row.get("home", HOME)
	_place_commander(_home)
	for unit: Array in row.get("elite_units", row.units) if elite else row.units:
		spawn(unit[0], _home + unit[1], elite and unit.size() < 3)
	if row.get("towers", false):
		_place_tower("W2")
		_place_tower("W3")
	_stone_due = row.get("stone", false)
	for i in _buttons.size():
		_buttons[i].modulate = Color(1.0, 0.72, 0.35) if i == index else Color.WHITE


## Puts one monster on the field, on the floor nearest at.
func spawn(unit: String, at: Vector3, as_elite := false) -> Enemy:
	var enemy := (load(UNITS % unit) as PackedScene).instantiate() as Enemy
	var data := enemy.data.duplicate() as EnemyData
	if not data.ignores_hero:
		var rules: Array[StringName] = [&"PLAYER"]
		rules.append_array(data.target_rules.filter(func(rule: StringName) -> bool: return rule != &"PLAYER"))
		data.target_rules = rules
		data.aggro_range = maxf(data.aggro_range, 30.0)
	enemy.data = data
	enemy.position = at
	enemy.rotation.y = -PI / 2.0
	if as_elite:
		var cfg := Enemy.DEFAULT_SCALE_CONFIG
		enemy.apply_wave_scale(cfg.elite_hp_mult, cfg.elite_damage_mult, 1.0, 1, cfg)
		enemy.make_elite(cfg.elite_size)
	_units.add_child(enemy)
	return enemy


## Every monster of the roster standing still beside the commander.
func show_lineup() -> void:
	_clear()
	_lineup = true
	_home = HOME
	var middle := Vector3(0.0, 0.0, 0.0)
	for row in LINEUP.size():
		var units: Array = LINEUP[row]
		for i in units.size():
			var across := (i - (units.size() - 1) * 0.5) * (5.0 if row == 2 else 3.8)
			var enemy := spawn(units[i][0], middle + RIGHT * across + NEAR * (4.5 - 4.8 * row))
			enemy.rotation.y = atan2(NEAR.x, NEAR.z)
			enemy.set_physics_process(false)
			enemy.spawn_grace = true
			enemy.play_anim(&"idle")
			var tag := Label3D.new()
			tag.text = units[i][1]
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.pixel_size = 0.01
			tag.outline_size = 12
			tag.position.y = -0.3
			enemy.add_child(tag)
	_place_commander(middle + NEAR * 8.0)
	var view := Vector3(-0.441, 0.616, 0.653)
	_lineup_camera.look_at_from_position(middle + view * 40.0, middle)
	_lineup_camera.make_current()
	for i in _buttons.size():
		_buttons[i].modulate = Color(1.0, 0.72, 0.35) if i == ROSTER.size() else Color.WHITE


func _clear() -> void:
	for child in _units.get_children():
		_units.remove_child(child)
		child.queue_free()
	for slot: Node in _level.find_children("*", "Slot", true, false):
		(slot as Slot).set_state(Enums.SlotState.EMPTY)
	for manager in get_children():
		if manager is TelegraphFxManager:
			(manager as TelegraphFxManager).clear()
	var rig := _level.get_node_or_null(^"CameraRig/Camera3D") as Camera3D
	if rig != null:
		rig.make_current()
	_clock = 0.0
	_empty_for = 0.0
	_swing_left = 0.0
	_stone_due = false


func _place_commander(at: Vector3) -> void:
	_commander.global_position = at
	_commander.velocity = Vector3.ZERO
	var health: HealthComponent = _commander.health
	health.hp = health.max_hp
	_commander.status.clear()
	_commander.set(&"silenced_left", 0.0)
	var venom := _commander.get_node_or_null(^"WaspVenom")
	if venom != null:
		venom.free()


func _place_tower(slot_name: String) -> void:
	var slot := _level.get_node(^"Slots").find_child(slot_name, true, false) as Slot
	if slot != null and slot.is_free():
		slot.place_tower(ARROW.instantiate() as Tower)


func _physics_process(delta: float) -> void:
	_keep_up(_commander.health)
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	if fortress != null:
		_keep_up(fortress.health)
	_update_text()
	if _lineup:
		_commander.set(&"auto_aim", Vector3.INF)
		return
	_clock += delta
	if _stone_due and auto and _clock >= STONE_AFTER:
		_stone_due = false
		_lob_stone()
	var living := get_tree().get_nodes_in_group(&"enemy")
	_empty_for = _empty_for + delta if living.is_empty() else 0.0
	if _empty_for >= RESTART_AFTER:
		show_entry(index)
		return
	_drive(living, delta)


func _keep_up(health: HealthComponent) -> void:
	if health.hp < health.max_hp * 0.35:
		health.hp = health.max_hp
		health.hp_changed.emit(health.hp, health.max_hp)


## The nearer stone thrower throws at the golem by itself, so the crack shows without playing.
func _lob_stone() -> void:
	var target: Node3D
	for node in get_tree().get_nodes_in_group(&"enemy"):
		target = node
	if target == null:
		return
	var thrower: Node3D
	for node in get_tree().get_nodes_in_group(&"siege_catapult"):
		if thrower == null or target.global_position.distance_to(node.global_position) \
				< target.global_position.distance_to(thrower.global_position):
			thrower = node
	if thrower == null:
		return
	var at := Vector3(target.global_position.x, 0.0, target.global_position.z)
	var from: Vector3 = thrower.release_point(at)
	var flying: Vector2 = thrower.flight_to(at)
	var rock: Node3D = Stones.stone(0.55)
	_units.add_child(rock)
	rock.global_position = from
	EventBus.sfx_requested.emit(&"siege_launch", thrower.global_position, -1)
	var flight := rock.create_tween()
	flight.tween_method(func(t: float) -> void:
		rock.global_position = thrower.arc(from, at + Vector3.UP * 0.4, flying.y, t)
		rock.rotate_x(0.2), 0.0, 1.0, flying.x)
	flight.tween_callback(func() -> void:
		Fx.blast(_units, at, 2.0)
		EventBus.sfx_requested.emit(&"siege_impact", at, -1)
		thrower._strike_enemies(at)
		rock.queue_free())


## The fox fighting on its own: it swings at whatever comes within reach and walks back to its spot.
func _drive(living: Array, delta: float) -> void:
	var input: CommanderInput = _commander.get(&"_cmd_input")
	if not auto:
		_commander.set(&"auto_aim", Vector3.INF)
		input.guided_move = Vector2.ZERO
		return
	var nearest: Enemy = null
	var best := INF
	for node in living:
		var enemy := node as Enemy
		var distance := _commander.global_position.distance_to(enemy.global_position)
		if distance < best:
			best = distance
			nearest = enemy
	_commander.set(&"auto_aim", nearest.global_position if nearest != null else _home + Vector3.RIGHT * 5.0)
	_swing_left -= delta
	if nearest != null and best <= SWORD_DISTANCE and _swing_left <= 0.0:
		_swing_left = 1.1
		input.register_press(&"attack")
	var spot := _home
	var row: Dictionary = ROSTER[index]
	if row.get("chase", false):
		spot = nearest.global_position if nearest != null and best > SWORD_DISTANCE - 0.6 else _commander.global_position
	var back := spot - _commander.global_position
	back.y = 0.0
	var camera := get_viewport().get_camera_3d()
	if back.length() < 0.6 or camera == null:
		input.guided_move = Vector2.ZERO
		return
	var forward := Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z).normalized()
	var right := forward.cross(Vector3.UP)
	var way := back.normalized()
	input.guided_move = Vector2(way.dot(right), -way.dot(forward))


func _update_text() -> void:
	if _lineup:
		_title.text = "Cả đội"
		_label.text = "Cả đội đứng hàng, tên ở dưới chân mỗi con.\n← → hoặc bấm tên bên trái để xem từng con đánh."
		return
	var row: Dictionary = ROSTER[index]
	_title.text = "%d/%d  %s%s" % [index + 1, ROSTER.size(), row.title, "  [ELITE]" if elite else ""]
	var about: String = row.text
	if elite:
		about = row.elite
	var health: HealthComponent = _commander.health
	_label.text = "%s\nCáo: %d/%d máu   |   %s   |   ← → đổi quái   T tự diễn / tự chơi   E thường / elite   Enter diễn lại   0 cả đội" % [
			about, health.hp, health.max_hp,
			"đang TỰ DIỄN" if auto else "BẠN ĐANG CHƠI (WASD, chuột, Space)"]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_LEFT:
			show_entry(index - 1)
		KEY_RIGHT:
			show_entry(index + 1)
		KEY_ENTER, KEY_KP_ENTER:
			show_entry(index)
		KEY_0:
			show_lineup()
		KEY_T:
			auto = not auto
		KEY_E:
			elite = not elite
			show_entry(index)
		_:
			return
	get_viewport().set_input_as_handled()
