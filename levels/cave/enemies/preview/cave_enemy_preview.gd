extends Node3D
## Every monster of the cave map, one at a time, on the map, fighting the real commander. Run this
## scene with F6. Arrows or the list change monster, T switches between the fox fighting on its own
## and you playing it, Enter starts the fight again, 0 lines the whole roster up, E makes the units elites.
## 9 stages a boss's armour breaking (BreakCutscene): the boss on screen, else the crystal golem.
## In here every unit hunts the commander, so the fight comes to you; on the map most of them
## march on the Fortress. The commander is healed when it runs low.

const LEVEL := "res://levels/cave/cave_level.tscn"
const BROOD := preload("res://levels/cave/brood.tscn")
const BROOD_DATA := preload("res://levels/cave/brood_data.tres")
const COMMANDER := preload("res://levels/cave/enemies/preview/preview_commander.tscn")
const UNITS := "res://levels/cave/enemies/units/%s.tscn"
const ARROW := preload("res://entities/tower/arrow.tscn")
const CANNON := preload("res://entities/tower/cannon.tscn")
const FX: Array[String] = [
	"res://entities/projectile/projectile_pool.tscn",
	"res://art/vfx/telegraph_fx_manager.gd",
	"res://art/vfx/hit_fx_manager.gd",
	"res://art/vfx/immune_fx_manager.gd",
	"res://art/vfx/weapon_fx_manager.gd",
	"res://art/vfx/skill_fx_manager.gd",
	"res://art/vfx/enemy_explosion_fx_manager.tscn",
]
const DAMAGE_NUMBERS := preload("res://art/vfx/damage_number_layer.gd")
const BreakCutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const CaveBoss := preload("res://levels/cave/enemies/cave_boss.gd")
## Seconds into a staged fight before the armour is broken for you.
const BREAK_AFTER := 1.5
## Where the commander stands for most fights, and for the bats, close under the wall.
const HOME := Vector3(-2.0, 0.0, 4.0)
const WALL_HOME := Vector3(-13.0, 0.0, 2.0)
const SWORD_DISTANCE := 2.6
const RESTART_AFTER := 4.0
## The camera's "right" and "toward the viewer" on the ground, for the line-up.
const RIGHT := Vector3(0.829, 0.0, 0.559)
const NEAR := Vector3(-0.559, 0.0, 0.829)

## The line-up, front row first: [unit, name under it].
const LINEUP: Array = [
	[["miner", "Thợ mỏ"], ["frost_archer", "Cung thủ"], ["bomber", "Thuốc nổ"], ["jade_guard", "Vệ binh"],
		["frost_mage", "Pháp sư"], ["ice_bones", "Xương băng"]],
	[["fallen_barbarian", "Dũng sĩ sa ngã"], ["haunted_armour", "Giáp ma"],
		["spider", "Nhện"], ["spider_rider", "Cung cưỡi nhện"], ["bat", "Dơi"]],
	[["slime_small", "Slime nhỏ"], ["slime_medium", "Slime vừa"], ["slime", "Slime lớn"],
		["snow_troll", "Troll tuyết"], ["ice_giant", "Khổng lồ 2 đầu"], ["ice_golem", "Băng Thạch (boss)"]],
	[["cave_jailer", "Cai Ngục (boss)"], ["cave_shield", "Khiên Mộ (boss)"], ["cave_priest", "Chủ Tế (boss)"],
		["cave_crystal", "Tinh Thạch (boss)"], ["cave_abyss", "Chủ Vực (boss)"]],
]
## Each entry: title, how it fights, units as [scene, offset from home], and what else it needs
## (towers on the wall, a cocoon at an offset from home). On its own the fox waits at home; with
## "chase" it runs at the nearest monster, with "flank" it goes round behind it. "elite" tells what an elite adds,
## and "elite_units" are who fights in place of units then, only the first of them an elite.
## With "spare_piles" the fox leaves a fallen unit alone, to show it stand up.
## "elite_hp" is the share of its HP an elite starts with, for one whose skill comes late in a fight.
const ROSTER: Array[Dictionary] = [
	{"title": "Xương thợ mỏ", "text": "Quân cận chiến cơ bản (như Grunt): đi thành đàn, áp sát rồi bổ cuốc.",
		"units": [["miner", Vector3(8, 0, -2)], ["miner", Vector3(9, 0, 0)], ["miner", Vector3(8, 0, 2)]],
		"elite": "Đào hang chui xuống đất (không gì chạm tới), đất nứt chạy tới cáo rồi nó trồi lên sau lưng (vòng đỏ).",
		"elite_units": [["miner", Vector3(12, 0, 0)]]},
	{"title": "Cung thủ băng", "text": "Như Archer: đứng xa bắn tên, ưu tiên trụ trên tường.",
		"units": [["frost_archer", Vector3(7, 0, -2.5)], ["frost_archer", Vector3(7, 0, 2.5)]],
		"elite": "Bắn 3 mũi tên xòe quạt (3 vạch đỏ), gai băng mọc dọc đường bay, trúng thì chậm. Đứng vào khe giữa hai vạch.",
		"elite_units": [["frost_archer", Vector3(7, 0, 0)]]},
	{"title": "Xương vác thuốc nổ", "text": "Như Suicide Squad ở map 1: nhảy bổ vào mục tiêu từ xa (vòng đỏ chỗ đáp) rồi nổ. Hạ lúc đang nhảy thì không nổ.",
		"units": [["bomber", Vector3(8, 0, -2)], ["bomber", Vector3(11, 0, 2)]], "home": WALL_HOME, "towers": true,
		"elite": "Nổ xong còn để lại vùng cháy.",
		"elite_units": [["bomber", Vector3(8, 0, 0)]]},
	{"title": "Vệ binh xanh ngọc", "text": "Như Knight: còn nửa máu thì không thể bị thương trong 5 giây (sáng vàng, hiện khiên).",
		"units": [["jade_guard", Vector3(7, 0, 0)]],
		"elite": "Còn 1/4 máu (hoặc trúng đòn đáng lẽ chết) thì hóa thành cục băng 4 giây: đứng im, không gì làm bị thương.\nRồi cục băng phát nổ (vòng đỏ), gây sát thương xung quanh, nó chui ra đầy máu. Một lần duy nhất. (Ở đây nó vào trận với 30% máu để thấy ngay.)", "elite_hp": 0.3},
	{"title": "Pháp sư băng", "text": "Đứng xa dựng 3 vòng gai băng nối nhau (vòng đỏ), vòng sau đón đầu hướng cáo chạy. Giữa hai lượt thì búng mảnh băng làm chậm. Bị áp sát thì chớp ra xa.",
		"units": [["frost_mage", Vector3(7, 0, -1.5)], ["frost_mage", Vector3(9, 0, 2)]], "chase": true,
		"elite": "Gọi bão tuyết: cáo ở xa thì bão trùm chỗ cáo đứng; cáo áp sát thì bão nổ ngay trên đầu nó, rộng và đau hơn.",
		"elite_units": [["frost_mage", Vector3(7, 0, 0)]]},
	{"title": "Slime băng", "text": "Đánh chết con lớn thì nó vỡ ra, 2 con vừa nhảy ra; con vừa chết lại ra 2 con nhỏ. Càng nhỏ càng nhanh.\nPhải diệt đủ 1 + 2 + 4 con. Con lớn để lại vũng băng làm chậm cáo.",
		"units": [["slime", Vector3(6, 0, 0)]],
		"elite": "Bị thương thì hút quái nhỏ ở gần vào bụng để hồi máu; giết nó thì con bị nuốt chui ra. (Ở đây nó vào trận với 60% máu để thấy ngay.)",
		"elite_units": [["slime", Vector3(7, 0, 0)], ["miner", Vector3(8.5, 0, -2)], ["miner", Vector3(8.5, 0, 2)]], "elite_hp": 0.6},
	{"title": "Nhện băng", "text": "Từ 3 con: vây vòng quanh cáo rồi lần lượt nhảy bổ (vạch đỏ báo trước), trúng thì chậm.\nDưới 3 con chỉ cắn thường.",
		"units": [["spider", Vector3(8, 0, -3)], ["spider", Vector3(9, 0, -1)], ["spider", Vector3(9, 0, 1)], ["spider", Vector3(8, 0, 3)]],
		"elite": "Phun tơ xuống chỗ cáo đứng (vòng đỏ). Giẫm vào thì dính chặt, không đi không lướt được: chém 2 nhát mới rách.",
		"elite_units": [["spider", Vector3(8, 0, 0)]]},
	{"title": "Dơi băng", "text": "Bay vào có quầng tím: trụ không bắn được (kiếm vẫn chém). Bám lên trụ thì hết quầng, trụ bắn chậm, ba con là tắt; Tháp cung bắn tới (dựng thêm sau 9 giây).\nKhiêu khích (Q) kéo dơi xuống đánh cáo. Bám lâu thì mỏi, tự sà xuống nghỉ.",
		"units": [["bat", Vector3(5, 0, 1)], ["bat", Vector3(7, 0, 4)]], "home": WALL_HOME, "towers": true,
		"elite": "Tới chân trụ thì hít hơi 1 giây (vòng tím) rồi thét thẳng lên: trụ quanh đó tê liệt 3 giây, xong nó mới leo.\nKhiêu khích (Q) hoặc đánh choáng trước khi thét là hụt.",
		"elite_units": [["bat", Vector3(5, 0, 1)]]},
	{"title": "Khổng lồ hai đầu", "text": "Áp sát thì nó giậm đất (vòng đỏ), giữ xa thì một đầu phun băng theo vạch, làm chậm. Đánh thường không cắt được chiêu (choáng thì được). Còn nửa máu thì vỡ một đầu: hết phun, đi và đánh nhanh hơn.\nĐứng gần kén thì kén chỉ ăn 40% sát thương. Cáo đi xa hơn 10 m thì nó quay về canh kén.",
		"units": [["ice_giant", Vector3(9, 0, 1.5)]], "brood": Vector3(8, 0, -3),
		"elite": "Hai đầu cùng ra chiêu: vừa giậm đất (vòng đỏ) vừa quét hơi băng hình quạt. Còn nửa máu thì một đầu rơi xuống thành bom băng, 3 giây sau nổ: chém 2 nhát cho vỡ hoặc chạy xa.\n(Ở đây nó vào trận với 52% máu để thấy ngay.)", "elite_hp": 0.52,
		"elite_units": [["ice_giant", Vector3(6.5, 0, 1)]]},
	{"title": "Giáp ma", "text": "Khiên đỡ gần hết sát thương từ phía trước (tia lửa), xoay người chậm: phải vòng ra sau lưng mà đánh.",
		"units": [["haunted_armour", Vector3(6, 0, 0)]], "flank": true, "chase": true,
		"elite": "Mỗi đòn khiên chặn được thành một đốm hồn lực. Đủ 4 đốm thì quăng tường lửa hồn (dải đỏ), rồi khiên rơi 3 giây:\nlúc đó đánh đâu cũng ăn. (Ở đây cáo đánh thẳng vào khiên để thấy nó tích.)",
		"elite_units": [["haunted_armour", Vector3(7, 0, 0)]]},
	{"title": "Dũng sĩ sa ngã", "text": "Lại gần thì gồng (vòng đỏ), vừa xoay rìu vừa lao vào, rồi bổ cho đất nứt chạy tiếp ra xa (dải đỏ).",
		"units": [["fallen_barbarian", Vector3(7, 0, -2)], ["fallen_barbarian", Vector3(9, 0, 2)]],
		"elite": "Dưới nửa máu thì nổi điên: xoay rìu đuổi theo cáo 4 giây, rồi chóng mặt đứng im 2 giây, lúc đó mà đánh.\n(Ở đây nó vào trận với 45% máu để thấy ngay.)", "elite_hp": 0.45,
		"elite_units": [["fallen_barbarian", Vector3(7, 0, 0)]]},
	{"title": "Xương băng", "text": "Mỗi nhát trúng làm cáo lạnh thêm: chậm dần, nhát thứ 3 đóng băng 0.8 giây. Cả đàn cộng dồn chung.",
		"units": [["ice_bones", Vector3(7, 0, -2)], ["ice_bones", Vector3(8, 0, 0)], ["ice_bones", Vector3(7, 0, 2)]],
		"elite": "Chết lần đầu thì rã thành đống xương, 3 giây sau đứng dậy với nửa máu, trừ khi bị chém 3 nhát vào đống xương.\n(Ở đây nó vào trận với 30% máu để thấy ngay. Cáo tự diễn chừa đống xương ra để thấy nó đứng dậy; bấm T để tự chém.)", "elite_hp": 0.3, "spare_piles": true,
		"elite_units": [["ice_bones", Vector3(7, 0, 0)]]},
	{"title": "Cung thủ cưỡi nhện", "text": "Giữ khoảng cách, vừa đi lùi vừa bắn. Giết nhện thì cung thủ rơi xuống đánh tiếp.",
		"units": [["spider_rider", Vector3(8, 0, -2)], ["spider_rider", Vector3(9, 0, 2)]], "chase": true,
		"elite": "Tất sát tiễn: dải đỏ ngắm theo cáo, khóa hướng rồi bắn, trúng mất 15% máu tối đa. Vừa ngắm vừa lùi.",
		"elite_units": [["spider_rider", Vector3(8, 0, 0)]]},
	{"title": "Troll tuyết", "text": "Chuỳ bổ xuống và quét ngang xen kẽ. Lại gần thì gầm, nhảy đập 2 nhịp đuổi theo rồi nện một cú lớn (vòng đỏ).\nĐể yên 3 giây thì tự hồi máu (vòng xanh lá): phải đánh liên tục.",
		"units": [["snow_troll", Vector3(7, 0, 0)]],
		"elite": "Cáo ở xa thì nó vo tuyết rồi lăn cầu tuyết tới (vạch đỏ): càng lăn càng to, càng nhanh, càng đau, trúng thì văng.\nNé sang bên, hoặc chém một nhát cho vỡ lúc còn nhỏ.",
		"elite_units": [["snow_troll", Vector3(12, 0, 0)]]},
	{"title": "Băng Thạch (boss)", "text": "Áp sát: đập hai tay (vòng đỏ) hoặc quét tay một cung rộng. Đứng xa: nó ném tảng băng, chỗ rơi thành vũng làm chậm.\nĐánh hết giáp thì sang pha hai.",
		"units": [["ice_golem", Vector3(9, 0, 0)]], "chase": true},
	{"title": "Băng Thạch: vỡ giáp", "text": "Vân rực sáng, thêm Gai băng ba vòng: nện ba nhịp, mỗi nhịp một vòng xa hơn.",
		"units": [["ice_golem", Vector3(8, 0, 0)]], "chase": true, "broken": true},
	{"title": "Cai Ngục (boss)", "text": "Quay móc trên đầu, bám theo và ném đón đầu cáo (vạch đỏ chỉ hiện lúc sắp ném: lướt qua để né); trúng thì kéo về rồi giậm một vòng rộng: phải lướt mới kịp ra. Gần thì chém quét, vung, và Lốc xích: quay xích quanh người vừa đi vừa quất.\nĐánh hết giáp thì sang pha hai.",
		"units": [["cave_jailer", Vector3(8, 0, 0)]], "chase": true},
	{"title": "Cai Ngục: vỡ giáp", "text": "Pha hai: cùng chiêu, nhanh và hung hơn.",
		"units": [["cave_jailer", Vector3(7, 0, 0)]], "chase": true, "broken": true},
	{"title": "Khiên Mộ (boss)", "text": "Chính diện đỡ gần hết sát thương. Húc thẳng một đường dài (trúng thì văng ngang): dụ nó húc vào cột đá thì choáng 3 giây, đánh vào lưng. Cáo ra sau lưng thì nó giậm vòng quanh. Giáng khiên: nhảy đập xuống chỗ cáo đứng.\nĐánh hết giáp thì sang pha hai.",
		"units": [["cave_shield", Vector3(10, 0, 0)]], "chase": true},
	{"title": "Khiên Mộ: vỡ giáp", "text": "Pha hai: cùng chiêu, nhanh và hung hơn.",
		"units": [["cave_shield", Vector3(9, 0, 0)]], "chase": true, "broken": true},
	{"title": "Chủ Tế (boss)", "text": "Ba nửa vòng băng và lửa hồn đỏ luân phiên: đổi chỗ theo nhịp. Gọi kén làm khiên cho nó: đập kén. Đứng xa thì nó cho một hàng cột lửa hồn trồi lên chạy về phía cáo: bước ra khỏi hàng.\nĐánh hết giáp thì sang pha hai.",
		"units": [["cave_priest", Vector3(8, 0, 0)]], "chase": true},
	{"title": "Chủ Tế: vỡ giáp", "text": "Pha hai: cùng chiêu, nhanh và hung hơn.",
		"units": [["cave_priest", Vector3(7, 0, 0)]], "chase": true, "broken": true},
	{"title": "Tinh Thạch (boss)", "text": "Trồng 3 cụm tinh thể làm giáp (giảm sát thương) và khoá trụ gần đó: đập tinh thể. Giữ các chiêu của golem.\nĐánh hết giáp thì sang pha hai.",
		"units": [["cave_crystal", Vector3(9, 0, 0)]], "chase": true},
	{"title": "Tinh Thạch: vỡ giáp", "text": "Pha hai: cùng chiêu, nhanh và hung hơn.",
		"units": [["cave_crystal", Vector3(8, 0, 0)]], "chase": true, "broken": true},
	{"title": "Chủ Vực (boss)", "text": "Thạch nhũ rơi (vòng đỏ); quay mỏ neo rồi quất vòng 300°; Miệng vực hút cáo vào; Vết nứt xoè theo sàn; Lặn vực rồi trồi dưới chân; Sóng vực có khoảng hở xanh.\nNửa máu thì sàn tối, thêm Nhật thực: chạy vào vòng sáng. Đánh hết giáp thì sang pha hai.",
		"units": [["cave_abyss", Vector3(10, 0, 0)]], "chase": true},
	{"title": "Chủ Vực: vỡ giáp", "text": "Pha hai: cùng chiêu, nhanh và hung hơn.",
		"units": [["cave_abyss", Vector3(9, 0, 0)]], "chase": true, "broken": true},
]

## What the spawner makes of an elite.
const SCALE: ScaleConfig = preload("res://data/config/scale_config.tres")

var index := 0
var auto := true
## Units come out as elites.
var elites := false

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
var _arrow_due := false
var _cutscene := BreakCutscene.new()
## The boss whose break is to be staged, and the seconds until its armour is broken for you; below
## zero, it is not.
var _staged: CaveBoss
var _break_in := -1.0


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
	add_child(_cutscene)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	_units = Node3D.new()
	_units.name = "Units"
	add_child(_units)
	_commander = COMMANDER.instantiate() as CharacterBody3D
	add_child(_commander)
	_commander.global_position = HOME
	_lineup_camera = Camera3D.new()
	_lineup_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_lineup_camera.size = 20.0
	add_child(_lineup_camera)
	_build_ui()
	# "-- cave_abyss" on the command line opens on that unit's first fight, "-- spider elite" on its elite's.
	var asked := OS.get_cmdline_user_args()
	elites = asked.has("elite")
	var first := 0
	for i in ROSTER.size():
		if not asked.is_empty() and ROSTER[i].units[0][0] == asked[0]:
			first = i
			break
	show_entry(first)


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
	_add_button("E. Bật / tắt tinh anh", toggle_elites)
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(bottom)
	var rows := VBoxContainer.new()
	bottom.add_child(rows)
	_title.add_theme_font_size_override(&"font_size", 24)
	_title.add_theme_color_override(&"font_color", Color(0.65, 0.95, 1.0))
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
	var with_help := elites and row.has("elite_units")
	var units: Array = row.elite_units if with_help else row.units
	for unit: Array in units:
		var enemy := spawn(unit[0], _home + unit[1], elites and (not with_help or unit == units[0]))
		if enemy.is_elite and row.has("elite_hp"):
			enemy.health.hp = roundi(enemy.health.max_hp * float(row.elite_hp))
			enemy.invuln_used = true
		if row.get("broken", false):
			# The whole armour in one blow: it starts the second phase at once.
			var boss := enemy as BossEnemy
			boss.spawn_grace = false
			boss.take_damage(DamageInfo.new(boss.current_armor_hp * 4))
	if row.has("brood"):
		_drop_cocoon(_home + row.brood)
	if row.get("towers", false):
		_place_tower("W3", CANNON)
		_arrow_due = true
	for i in _buttons.size():
		_buttons[i].modulate = Color(0.65, 0.95, 1.0) if i == index else Color.WHITE


## Starts a boss's fight over and breaks its armour shortly, staged: the boss on screen when it is
## one, else the crystal golem.
func stage_break() -> void:
	var entry := index
	if _lineup or _boss_on_field() == null:
		for i in ROSTER.size():
			if ROSTER[i].units[0][0] == "cave_crystal":
				entry = i
				break
	show_entry(entry)
	_staged = _boss_on_field()
	# A row that shows a boss already broken has nothing left to stage.
	if _staged != null and _staged.phase_broken:
		show_entry(entry - 1)
		_staged = _boss_on_field()
	_break_in = BREAK_AFTER


func _boss_on_field() -> CaveBoss:
	for child in _units.get_children():
		var boss := child as CaveBoss
		if boss != null and not boss.is_dead and not boss.is_queued_for_deletion():
			return boss
	return null


func _on_boss_phase_changed(phase: StringName) -> void:
	if phase != &"TRANSITION" or not is_instance_valid(_staged) \
			or _staged.current_phase != Enums.BossPhase.TRANSITION:
		return
	# Once the blow that broke it is done with.
	_cutscene.play.call_deferred(_staged)
	_staged = null


func toggle_elites() -> void:
	elites = not elites
	show_entry(index)


## Puts one unit of the cave on the field.
func spawn(unit: String, at: Vector3, elite := false) -> Enemy:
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
	_units.add_child(enemy)
	if elite:
		enemy.apply_wave_scale(SCALE.elite_hp_mult, SCALE.elite_damage_mult, 1.0)
		enemy.make_elite(SCALE.elite_size)
	return enemy


## A cocoon of the wave, for the monster that guards one. It holds nothing here.
func _drop_cocoon(at: Vector3) -> void:
	var brood := BROOD.instantiate() as Enemy
	brood.data = BROOD_DATA.duplicate()
	brood.position = at
	_units.add_child(brood)


## Every monster of the roster standing still beside the commander.
func show_lineup() -> void:
	_clear()
	_lineup = true
	_home = HOME
	var middle := Vector3(2.0, 0.0, 3.0)
	for row in LINEUP.size():
		var units: Array = LINEUP[row]
		for i in units.size():
			var across := (i - (units.size() - 1) * 0.5) * (4.0 if row == 2 else 3.2)
			var enemy := spawn(units[i][0], middle + RIGHT * across + NEAR * (4.0 - 4.4 * row))
			enemy.rotation.y = atan2(NEAR.x, NEAR.z)
			enemy.set_physics_process(false)
			enemy.spawn_grace = true
			enemy.play_anim(&"general/Idle_A")
			var tag := Label3D.new()
			tag.text = units[i][1]
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.pixel_size = 0.01
			tag.outline_size = 12
			tag.position.y = -0.3
			enemy.add_child(tag)
	_place_commander(middle + NEAR * 7.5)
	var view := Vector3(-0.441, 0.616, 0.653)
	_lineup_camera.look_at_from_position(middle + view * 40.0, middle)
	_lineup_camera.make_current()
	for i in _buttons.size():
		_buttons[i].modulate = Color(0.65, 0.95, 1.0) if i == ROSTER.size() else Color.WHITE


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
	_arrow_due = false
	_break_in = -1.0
	_staged = null


func _place_commander(at: Vector3) -> void:
	_commander.global_position = at
	_commander.velocity = Vector3.ZERO
	var health: HealthComponent = _commander.health
	health.hp = health.max_hp
	_commander.status.clear()
	_commander.remove_meta(&"cave_chill")


func _place_tower(slot_name: String, scene: PackedScene) -> void:
	var slot := _level.get_node(^"Slots").find_child(slot_name, true, false) as Slot
	if slot != null and slot.is_free():
		slot.place_tower(scene.instantiate() as Tower)


func _physics_process(delta: float) -> void:
	var health: HealthComponent = _commander.health
	if health.hp < health.max_hp * 0.35:
		health.hp = health.max_hp
		health.hp_changed.emit(health.hp, health.max_hp)
	_update_text()
	if _lineup:
		_commander.set(&"auto_aim", Vector3.INF)
		return
	_clock += delta
	if _break_in >= 0.0:
		_break_in -= delta
		if _break_in < 0.0 and is_instance_valid(_staged):
			_staged.spawn_grace = false
			# Exactly the armour left, whatever shields the boss.
			_staged.lose_current_hp_share(float(_staged.current_armor_hp)
					/ (_staged.current_armor_hp + _staged.current_core_hp))
	if _arrow_due and _clock >= 9.0:
		_arrow_due = false
		_place_tower("W2", ARROW)
	var living := get_tree().get_nodes_in_group(&"enemy")
	_empty_for = _empty_for + delta if living.is_empty() else 0.0
	if _empty_for >= RESTART_AFTER:
		show_entry(index)
		return
	_drive(living, delta)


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
	if nearest != null and nearest.is_reviving and ROSTER[index].get("spare_piles", false):
		_swing_left = 0.5
	if nearest != null and best <= SWORD_DISTANCE and _swing_left <= 0.0:
		_swing_left = 0.9
		input.register_press(&"attack")
	var spot := _home
	var row: Dictionary = ROSTER[index]
	if nearest != null and row.get("flank", false) and not nearest.is_elite:
		# Always a step further round it than the fox is now: it cannot turn that fast.
		var out := _commander.global_position - nearest.global_position
		out.y = 0.0
		spot = nearest.global_position + out.normalized().rotated(Vector3.UP, 1.0) * 2.2
	elif nearest != null and row.get("chase", false) and best > SWORD_DISTANCE - 0.6:
		spot = nearest.global_position
	elif row.get("chase", false):
		spot = _commander.global_position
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
	_title.text = "%d/%d  %s%s" % [index + 1, ROSTER.size(), ROSTER[index].title, " (tinh anh)" if elites else ""]
	var health: HealthComponent = _commander.health
	_label.text = "%s\nCáo: %d/%d máu, tốc độ %.1f   |   %s   |   ← → đổi quái   T tự diễn / tự chơi   Enter diễn lại   E tinh anh   0 cả đội\n9: xem boss vỡ giáp (đang ở mục boss nào thì diễn boss đó)" % [
			ROSTER[index].elite if elites and ROSTER[index].has("elite") else ROSTER[index].text, health.hp, health.max_hp, _commander.get_move_speed(),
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
		KEY_9:
			stage_break()
		KEY_E:
			toggle_elites()
		KEY_T:
			auto = not auto
		_:
			return
	get_viewport().set_input_as_handled()
