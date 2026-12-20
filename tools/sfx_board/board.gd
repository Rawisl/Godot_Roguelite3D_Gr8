extends Control
## Listening board for every changed sound, the new take beside the old one: F6, then click.
## Library sounds go through AudioManager, so their volumes and limits are the game's own.
## "Trận đông" repeats them as densely as a late wave.

const BULWARK_CUES: Dictionary = preload("res://audio/skill_sfx.gd").BULWARK_CUES
const SFX := "res://audio/sfx/"
const BATTLE_SECONDS := 10.0
## Old sounds are [file under audio/sfx, volume dB, pitch], several of them layered. An empty
## list: the moment was silent before.
const OLD_WHIRL := "skills/whirlwind.ogg"
const OLD_CRY := "565954__algoto__monster-cry.wav"
const OLD_ROCK := "skills/ground_pound_2.ogg"

var _battle_left := 0.0
var _next: Dictionary = {}
var _music_on := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	add_child(scroll)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 32)
	scroll.add_child(columns)
	_build_combat(_column(columns, "Trụ, quái, xây dựng"))
	_build_melee(_column(columns, "Chém và trúng đòn"))
	_build_centipede(_column(columns, "Boss rết"))
	_build_bulwark(_column(columns, "Boss Bulwark"))
	_build_battle(_column(columns, "Nghe trong trận"))


func _build_combat(column: VBoxContainer) -> void:
	_row(column, "Trụ tên bắn", _cue(&"tower_arrow_shot"),
			[["394186__saturdaysoundguy__slingshot-fly-by-2.wav", -3.0, 1.0]])
	_row(column, "Trụ pháo bắn", _cue(&"tower_cannon_shot"), [])
	_row(column, "Quái chết", _cue(&"enemy_death"), [])
	_row(column, "Quái nổ (cảm tử)", _cue(&"enemy_explode"), [])
	_row(column, "Xây trụ", _cue(&"tower_build"), [])
	_row(column, "Nâng cấp trụ", _cue(&"tower_upgrade"), [])
	_row(column, "Chỉ huy gục", _cue(&"commander_die"), [])
	_row(column, "Chỉ huy hồi sinh", _cue(&"commander_revive"), [])
	_row(column, "Uống thuốc", _cue(&"potion"), [])
	_row(column, "Bị từ chối", _cue(&"deny"), [])
	var draw := [["wave_deck_draw.wav", 0.0, 1.0]]
	_row(column, "Mở wave thường", _cue(&"wave_horn"), draw)
	_row(column, "Intro boss", _cue(&"boss_horn"), draw)
	_row(column, "Hạ được boss", _cue(&"boss_defeated"), [])


func _build_melee(column: VBoxContainer) -> void:
	var wood := [["impactWood_light_001.wav", -2.0, 1.0]]
	_row(column, "Vung kiếm", _files([["combat/swing.wav", -8.0, 1.0]]), [["skills/sword.ogg", -8.0, 1.0]])
	_row(column, "Vung đòn kết", _files([["combat/swing_finisher.wav", -8.0, 1.0]]), [["skills/sword_long.ogg", -8.0, 1.0]])
	_row(column, "Chém trúng xương", _cue(&"sword_hit_bone"), wood)
	_row(column, "Chém trúng giáp", _cue(&"sword_hit_armor"), wood)
	_row(column, "Đòn kết trúng", func() -> void:
		AudioManager.play(&"sword_finisher")
		AudioManager.play(&"sword_hit_bone"), wood)
	_row(column, "Chỉ huy trúng đòn", _cue(&"commander_hit"), [["impactPunch_heavy_001.wav", 0.0, 1.0]])
	_row(column, "Trụ, kỹ năng trúng quái", _cue(&"enemy_hit"), wood)
	_row(column, "Quái thường vung đòn", _cue(&"enemy_swing"), [])
	_row(column, "Quái bắn cung", _cue(&"enemy_bow"), [])
	_row(column, "Quái đập trụ, thành", _cue(&"enemy_siege"), [])
	_row(column, "Boss gầm cuồng nộ", _cue(&"boss_enraged"), [["565954__algoto__monster-cry.wav", 0.0, 1.0]])
	_row(column, "Báo trước cú dậm", _cue(&"boss_stomp_windup"), [["boss_stomp_windup.wav", 0.0, 1.0]])
	var line := _line(column, "Cả chuỗi 3 đòn")
	_button(line, "Mới", func() -> void: _combo(false))
	_button(line, "Cũ", func() -> void: _combo(true))


func _build_centipede(column: VBoxContainer) -> void:
	_row(column, "Gầm báo chiêu", _files([["centipede/roar.wav", -5.0, 1.0]]), [[OLD_CRY, -9.0, 1.18]])
	_row(column, "Chém thường", _files([["centipede/slash_1.wav", -7.0, 1.0]]), [[OLD_WHIRL, -7.0, 1.24]])
	_row(column, "Chém nặng", _files([["centipede/slash_heavy_1.wav", -4.0, 1.0]]), [[OLD_WHIRL, -7.0, 0.92]])
	_row(column, "Phun độc", _files([["centipede/spit.wav", -5.0, 1.0]]), [["53413__bernzsed__spray.mp3", 2.0, 1.0]])
	_row(column, "Nọc rơi thành vũng", _files([["centipede/splash.wav", -6.0, 1.0]]), [])
	_row(column, "Vũng độc sôi (2 giây)", _files([["centipede/sizzle_loop.wav", -15.0, 1.0]]), [["../ambience/rain_loop.ogg", -15.0, 0.78, 2.0]])
	_row(column, "Lăn (3 giây)", func() -> void: _roll(), [])
	_row(column, "Vỡ giáp", _files([["centipede/armor_break.wav", -3.0, 1.0]]),
			[["sign_chain.wav", -6.0, 1.22], [OLD_ROCK, -6.0, 1.08]])
	_row(column, "Chết", _files([["centipede/death.wav", -3.0, 1.0]]),
			[[OLD_CRY, -8.0, 0.83], ["skills/blade_rain_land.ogg", -9.0, 1.18]])


func _build_bulwark(column: VBoxContainer) -> void:
	var rocks := [["skills/ground_pound_1.ogg", -10.0, 0.87]]
	# action: [name, old layers]
	var rows := {
		&"slash": ["Chém ngang", [[OLD_WHIRL, -7.0, 0.66]]],
		&"stab": ["Đâm", [[OLD_WHIRL, -7.0, 0.82]]],
		&"downswing": ["Bổ xuống", [[OLD_WHIRL, -7.0, 0.76]]],
		&"impact": ["Nện đất", [[OLD_WHIRL, -7.0, 0.54]]],
		&"block": ["Khiên đỡ", []],
		&"bash": ["Hất khiên", []],
		&"shield_break": ["Vỡ khiên", []],
		&"axe_throw": ["Ném rìu", []],
		&"charge": ["Lao tới", []],
		&"armor_break": ["Vỡ giáp", rocks + [["skills/blade_rain_land.ogg", -7.0, 1.13]]],
		&"death": ["Chết", rocks + [["skills/gravity_well_burst.ogg", -6.0, 0.84]]],
	}
	for action: StringName in BULWARK_CUES:
		var cue: Dictionary = BULWARK_CUES[action]
		var row: Array = rows.get(action, [String(action), []])
		_row(column, row[0], func() -> void:
			var files: Array = cue.files
			_play_layers([["bulwark/%s.wav" % files.pick_random(), cue.db, 1.0]]), row[1])


func _build_battle(column: VBoxContainer) -> void:
	_button(column, "Bật / tắt nhạc trận", func() -> void:
		_music_on = not _music_on
		AudioManager.play_music(AudioManager.music.combat if _music_on else null))
	_button(column, "Trận đông (10 giây)", func() -> void:
		_battle_left = BATTLE_SECONDS
		_next.clear())
	_button(column, "Một đợt boss rết", func() -> void: _boss_fight())
	var note := Label.new()
	note.text = "Bật nhạc trước khi nghe trận:\ntù và, boss gục, chỉ huy gục\nlàm nhạc nhỏ lại một lúc."
	column.add_child(note)


func _column(parent: Control, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	parent.add_child(column)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override(&"font_size", 20)
	column.add_child(label)
	return column


func _line(parent: Control, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 170
	line.add_child(label)
	return line


func _row(parent: Control, text: String, play_new: Callable, old: Array) -> void:
	var line := _line(parent, text)
	_button(line, "Mới", play_new)
	var before := _button(line, "Cũ" if not old.is_empty() else "im", func() -> void: _play_layers(old))
	before.disabled = old.is_empty()
	before.custom_minimum_size.x = 40


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _cue(id: StringName) -> Callable:
	return func() -> void: AudioManager.play(id)


func _files(layers: Array) -> Callable:
	return func() -> void: _play_layers(layers)


func _play_layers(layers: Array) -> void:
	for layer: Array in layers:
		var player := _play_file(load(SFX + String(layer[0])), layer[1], layer[2])
		# A fourth value cuts a sound that loops after that many seconds.
		if layer.size() > 3:
			player.create_tween().tween_callback(player.queue_free).set_delay(layer[3])


func _play_file(stream: AudioStream, db: float, pitch: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = stream
	player.volume_db = db
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	return player


func _roll() -> void:
	var loop := (load(SFX + "centipede/roll_loop.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	var player := _play_file(loop, -6.0, 1.15)
	await _pause(3.0)
	player.queue_free()


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Three swings and their hits on one enemy, about as far apart as in the game.
func _combo(old: bool) -> void:
	for step in 3:
		var last := step == 2
		var swing: String
		if old:
			swing = "skills/sword_long.ogg" if last else "skills/sword.ogg"
		else:
			swing = "combat/swing_finisher.wav" if last else "combat/swing.wav"
		_play_layers([[swing, -8.0, 1.0]])
		await _pause(0.3 if last else 0.12)
		if old:
			_play_layers([["impactWood_light_001.wav", -2.0, 1.0]])
		else:
			if last:
				AudioManager.play(&"sword_finisher")
			AudioManager.play(&"sword_hit_bone")
		await _pause(0.45)


func _boss_fight() -> void:
	AudioManager.play(&"boss_horn")
	await _pause(3.0)
	_play_layers([["centipede/roar.wav", -5.0, 1.0]])
	await _pause(1.4)
	_play_layers([["centipede/slash_1.wav", -7.0, 1.0]])
	await _pause(0.6)
	_play_layers([["centipede/slash_heavy_1.wav", -4.0, 1.0]])
	AudioManager.play(&"commander_hit")
	await _pause(1.2)
	_play_layers([["centipede/spit.wav", -5.0, 1.0]])
	await _pause(0.6)
	_play_layers([["centipede/splash.wav", -6.0, 1.0]])
	await _pause(2.8)
	_roll()
	await _pause(3.2)
	_play_layers([["centipede/armor_break.wav", -3.0, 1.0]])
	await _pause(1.8)
	_play_layers([["centipede/death.wav", -3.0, 1.0]])
	await _pause(1.6)
	AudioManager.play(&"boss_defeated")


func _process(delta: float) -> void:
	if _battle_left <= 0.0:
		return
	_battle_left -= delta
	# id: average seconds between two requests.
	var rates := {&"tower_arrow_shot": 0.14, &"tower_cannon_shot": 0.9, &"enemy_hit": 0.12,
			&"sword_hit_bone": 0.5, &"sword_hit_armor": 1.1, &"sword_finisher": 1.9,
			&"enemy_death": 0.25, &"enemy_explode": 2.6, &"commander_hit": 1.7}
	for id: StringName in rates:
		_next[id] = float(_next.get(id, randf() * rates[id])) - delta
		if _next[id] <= 0.0:
			_next[id] = rates[id] * randf_range(0.4, 1.6)
			AudioManager.play(id)
