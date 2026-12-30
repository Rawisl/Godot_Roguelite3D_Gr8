class_name PlayBookPage
extends Control
## One unit of the drawing is a millimetre on the map. PlayBookScreen projects the same
## rectangles to the screen for all six destinations and the start seal.
const SIZE := Vector2i(2080, 1160)
const PARCHMENT := preload("res://art/ui/play_book/parchment.png")
const HEAD := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const Landmark := preload("res://levels/menu_room/campaign_landmark.gd")
## The first four sites form the campaign and fill the left of the sheet, staggered so that no two are level: it runs
## round from the upper left to the lower left. The two independent challenges sit in the upper right, over the note
## (MapNote).
const PINS: Dictionary[StringName, Vector2] = {
	GameModeData.CAMPAIGN: Vector2(262, 518),
	GameModeData.CAVE: Vector2(860, 585),
	GameModeData.INFERNO: Vector2(1090, 990),
	GameModeData.DARK_POINT: Vector2(465, 962),
	GameModeData.ENDLESS: Vector2(1330, 452),
	GameModeData.NIGHTMARE: Vector2(1800, 515),
}
## The most room the picture of a site takes over its pin.
const CAMPAIGN_ROOM := Vector2(440, 325)
const ROOMS: Dictionary[StringName, Vector2] = {
	GameModeData.DARK_POINT: Vector2(450, 290),
	GameModeData.ENDLESS: Vector2(430, 328),
	GameModeData.NIGHTMARE: Vector2(420, 375),
}
## Seconds the words of the note take to go and the new ones to come when another site is chosen.
const FADE_OUT := 0.13
const FADE_IN := 0.22
## Seconds the picture of a chosen site takes to fill with color and be lifted, while the one before is laid down.
const REVEAL := 0.64
## The names on the map of the modes that are no map of the campaign.
const CHALLENGES := {
	GameModeData.ENDLESS: &"play_book.endless",
	GameModeData.NIGHTMARE: &"play_book.nightmare",
}

@export_group("Colours")
@export var paper := Color("ecd9b0")
@export var ink := Color("38231a")
@export var seal := Color("8c2f25")
@export var spark := Color("d07a1c")
@export_group("")

## The selected destination, always one that is open.
var choice: StringName = GameModeData.CAMPAIGN
## The place under the pointer or with the keyboard on it: "mode_cave", "start" or nothing.
var hot := &"":
	set(value):
		if hot != value:
			hot = value
			redraw()
var note := MapNote.new()
## Sites open since the map was last seen, which are shown opening: from 0, still sealed, to 1.
var held: Dictionary[StringName, float] = {}
var _fade: Tween
var _landmarks: Dictionary[StringName, Landmark] = {}
var _trail := PackedVector2Array()
## For each dash of the trail the site it leads to, and how far along the way there it lies.
var _trail_to: Array[Array] = []
## The choice before, whose picture is laid down again.
var _before := &""
var _reveal: Tween
var _progress := 1.0


func _ready() -> void:
	size = Vector2(SIZE)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Draw the aged surface behind the ink. Its missing edges reveal the table in 3D.
	var surface := ColorRect.new()
	surface.size = size
	surface.show_behind_parent = true
	var stock := ShaderMaterial.new()
	stock.shader = preload("res://levels/menu_room/worn_parchment.gdshader")
	stock.set_shader_parameter(&"sheet_size", size)
	stock.set_shader_parameter(&"paper", paper)
	stock.set_shader_parameter(&"fibers", PARCHMENT)
	stock.set_shader_parameter(&"cell_noise", preload("res://art/textures/cell_noise.png"))
	surface.material = stock
	add_child(surface)
	_build_map()
	note.dress()
	add_child(note)


## Include the picture, its pin and the name in the same hit area.
static func mode_rect(id: StringName) -> Rect2:
	var room := room_of(id)
	return Rect2(PINS[id] - Vector2(room.x * 0.5, room.y + Landmark.PIN_GAP), Vector2(room.x, room.y + Landmark.PIN_GAP + 98.0))


static func room_of(id: StringName) -> Vector2:
	return ROOMS.get(id, CAMPAIGN_ROOM)


## Keeps the sites that opened with the first map sealed until they are shown opening (open_site).
func hold_new_sites() -> void:
	if GameState.get_setting(&"reduced_motion", false):
		return
	for id in PINS:
		if GameModeData.load_mode(id).needs_campaign and RunLoader.mode_unlocked(id):
			held[id] = 0.0


func open_site(share: float, id: StringName) -> void:
	held[id] = share
	redraw()


func is_open(id: StringName) -> bool:
	return _openness(id) >= 1.0


func _openness(id: StringName) -> float:
	return held.get(id, 1.0) if RunLoader.mode_unlocked(id) else 0.0


func select_mode(id: StringName, instant := false) -> void:
	if _reveal != null:
		_reveal.kill()
		_reveal = null
	instant = instant or GameState.get_setting(&"reduced_motion", false)
	# A site that is not open yet cannot be chosen.
	var next: StringName = id if PINS.has(id) and is_open(id) else GameModeData.CAMPAIGN
	if next != choice:
		_change_note(next, instant)
	_before = choice if next != choice else &""
	choice = next
	if instant:
		_set_reveal(1.0)
	else:
		_set_reveal(0.0)
		_reveal = create_tween()
		_reveal.tween_method(_set_reveal, 0.0, 1.0, REVEAL)


## The old words fade out and those of the new choice fade in. The scrap they stand on stays.
func _change_note(next: StringName, instant: bool) -> void:
	if _fade != null:
		_fade.kill()
	if instant:
		note.choice = next
		_set_note_alpha(1.0)
		return
	_fade = create_tween()
	_fade.tween_method(_set_note_alpha, note.self_modulate.a, 0.0, FADE_OUT)
	_fade.tween_callback(note.set.bind(&"choice", next))
	_fade.tween_method(_set_note_alpha, 0.0, 1.0, FADE_IN)


func _set_note_alpha(alpha: float) -> void:
	note.self_modulate.a = alpha
	redraw()


func _set_reveal(progress: float) -> void:
	_progress = progress
	redraw()


## Draws it once more, after something it shows has changed.
func redraw() -> void:
	for id in _landmarks:
		var rise := _progress if id == choice else (1.0 - _progress if id == _before else 0.0)
		_landmarks[id].show_state(rise, hot == StringName("mode_" + id), _openness(id))
	note.sealed = PINS.keys().any(func(id: StringName) -> bool: return not is_open(id))
	note.hot = hot == &"start"
	note.queue_redraw()
	queue_redraw()
	var view := get_viewport() as SubViewport
	if view != null:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_map() -> void:
	for id in PINS:
		var landmark := Landmark.new(id, room_of(id))
		landmark.position = PINS[id]
		add_child(landmark)
		_landmarks[id] = landmark

	var path := Curve2D.new()
	path.add_point(PINS[GameModeData.CAMPAIGN], Vector2.ZERO, Vector2(200, 25))
	path.add_point(PINS[GameModeData.CAVE], Vector2(-200, -5), Vector2(170, -15))
	path.add_point(Vector2(1160, 572), Vector2(-110, -4), Vector2(120, 6))
	path.add_point(Vector2(1338, 770), Vector2(0, -120), Vector2(0, 130))
	path.add_point(PINS[GameModeData.INFERNO], Vector2(170, 10), Vector2(-200, 20))
	path.add_point(PINS[GameModeData.DARK_POINT], Vector2(200, 15))
	var ends: Array[float] = []
	var stops: Array[StringName] = [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.INFERNO, GameModeData.DARK_POINT]
	for id in stops:
		ends.append(path.get_closest_offset(PINS[id]))
	for n in range(0, int(path.get_baked_length()), 37):
		var leg := 1
		while leg < stops.size() - 1 and n > ends[leg]:
			leg += 1
		_trail_to.append([stops[leg], inverse_lerp(ends[leg - 1], ends[leg], n)])
		_trail.append(path.sample_baked(n))
		_trail.append(path.sample_baked(n + 21))


func _draw() -> void:
	# The way to a sealed site is only faint. It is inked in as the site opens.
	var walked := PackedVector2Array()
	var ahead := PackedVector2Array()
	for i in _trail_to.size():
		var dashes := walked if _trail_to[i][1] < _openness(_trail_to[i][0]) * 1.6 else ahead
		dashes.append(_trail[i * 2])
		dashes.append(_trail[i * 2 + 1])
	if not walked.is_empty():
		draw_multiline(walked, ink, 5.5, true)
	if not ahead.is_empty():
		draw_multiline(ahead, Color(ink, 0.32), 5.5, true)
	for id in PINS:
		var at := PINS[id]
		var lit := hot == StringName("mode_" + id)
		var words := tr(CHALLENGES[id]) if CHALLENGES.has(id) else name_of(id)[1]
		draw_circle(at, 31, paper, true, -1, true)
		draw_circle(at, 24, ink, false, 5, true)
		var opened := _openness(id)
		if opened < 1.0:
			_draw_lock(at, opened)
		draw_string(HEAD, at + Vector2(-185, 80), words, HORIZONTAL_ALIGNMENT_CENTER, 370,
				fit(HEAD, words, 370, 40), seal if lit or id == choice else Color(ink, lerpf(0.6, 1.0, opened)))
		if lit:
			draw_line(at + Vector2(-68, 95), at + Vector2(68, 95), seal, 3, true)


## The padlock in the ring of a sealed site. As the site opens it rattles, springs open and drops off the map.
func _draw_lock(at: Vector2, opened: float) -> void:
	const ZOOM := 0.67
	var rattle := sin(opened * 130.0) * 4.0 * smoothstep(0.0, 0.08, opened)
	var gone := smoothstep(0.24, 0.72, opened)
	if gone > 0.0:
		rattle = 0.0
		var burst := 1.0 - pow(1.0 - gone, 2.0)
		draw_circle(at, 26.0 + 62.0 * burst, Color(spark, 0.75 * (1.0 - gone)), false, 9.0 * (1.0 - gone) + 1.0, true)
		for i in 12:
			var out := Vector2.from_angle(TAU * i / 12.0 + 0.2)
			var reach := 34.0 + (62.0 if i % 2 == 0 else 44.0) * burst
			draw_line(at + out * lerpf(30.0, reach, 0.55 + 0.4 * gone), at + out * reach, Color(spark, 1.0 - gone), 6.0, true)
	var tone := Color(ink, 1.0 - gone)
	var body := at + Vector2(rattle + 9.0 * gone, 54.0 * gone * gone)
	var bow := body + Vector2(5.0 * gone, -6.0 - 22.0 * smoothstep(0.0, 0.3, gone)) * ZOOM
	draw_arc(bow, 12.0 * ZOOM, PI + 0.7 * gone, TAU + 0.7 * gone, 20, tone, 5.0 * ZOOM, true)
	draw_rect(Rect2(body + Vector2(-18, -6) * ZOOM, Vector2(36, 28) * ZOOM), tone)


## What the note is headed with: "Chiến dịch · Màn 1", or the name of a challenge.
static func heading_of(id: StringName) -> String:
	if CHALLENGES.has(id):
		return String(TranslationServer.translate(CHALLENGES[id]))
	return "%s · %s" % [TranslationServer.translate(&"mode.campaign_page"), name_of(id)[0]]


## "Màn 1 · Trấn Môn Quan" as its number and its name; a mode without a number has an empty first part.
static func name_of(id: StringName) -> PackedStringArray:
	var parts := String(TranslationServer.translate(GameModeData.load_mode(id).name_key)).split(" · ", true, 1)
	return parts if parts.size() == 2 else PackedStringArray(["", parts[0]])


## The size of the letters at which the words fit in the width.
static func fit(font: Font, words: String, wide: float, letters: int) -> int:
	var long := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	return letters if long <= wide else maxi(int(letters * wide / long), 12)
