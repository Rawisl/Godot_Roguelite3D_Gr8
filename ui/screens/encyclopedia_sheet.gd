extends Control

const TITLE := preload("res://ui/theme/fonts/castle_serif_vi.tres")
const RULE := Color("#aa8a5d")
const SEAL := Color("#864937")
const PAPER := Color("#e8cea1")
@onready var scroll: ScrollContainer = %PaperScroll
@onready var content = %PaperContent
var content_shift := 0.0:
	set(value):
		content_shift = value
		_fit_content()
var group := ""
var page := ""
var curl := 0.0:
	set(value):
		curl = value
		queue_redraw()
var pins := [0.0, 0.0]

func set_page(category: String, caption: String) -> void:
	group = category
	page = caption
	var guide := group == "encyclopedia.huong_dan_choi"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if guide else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.set_process_input(not guide)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL if guide else Control.SIZE_FILL
	content.populate(group, page)
	scroll.scroll_vertical = 0
	queue_redraw()

func set_pin(value: float, index: int) -> void:
	pins[index] = value
	queue_redraw()

func _ready() -> void:
	resized.connect(_fit_content)
	_fit_content()

func _fit_content() -> void:
	var factor := minf(size.x / 1000.0, size.y / 810.0)
	scroll.position = Vector2((size.x - 1000 * factor) * 0.5 + 55 * factor, (58 + content_shift) * factor)
	scroll.size = Vector2(890, 627) * factor

func _draw() -> void:
	# The sheet uses a fixed typesetting grid; the paper fits inside its anchors.
	var factor := minf(size.x / 1000.0, size.y / 810.0)
	var start := Vector2((size.x - 1000 * factor) * .5, 0)
	draw_set_transform(start, 0, Vector2.ONE * factor)
	var fold_top := Vector2(992,803 - curl * 150)
	var fold_left := Vector2(992 - curl * 185,803)
	var edge := PackedVector2Array([Vector2(2,5),Vector2(430,1),Vector2(996,5),Vector2(999,380),fold_top,Vector2(795,806),Vector2(781,798),Vector2(774,805),Vector2(433,808),Vector2(7,802),Vector2(1,560)])
	if curl > 0.01:
		edge.insert(5,fold_left)
	draw_set_transform(start+Vector2(5,8)*factor,0,Vector2.ONE*factor)
	draw_colored_polygon(edge,Color("#1f171091"))
	draw_set_transform(start,0,Vector2.ONE*factor)
	draw_colored_polygon(edge,PAPER)
	for inset: int in [19,25]:
		var bottom := 803.0-inset
		var right := 999.0-inset
		var cut := maxf(0.0, curl*160-inset*2)
		draw_polyline(PackedVector2Array([Vector2(right,bottom-cut),Vector2(right,inset+3),Vector2(inset,inset+3),Vector2(inset,bottom),Vector2(right-cut,bottom)]),RULE,1,true)
	var seal := Vector2(905,732)
	draw_circle(seal+Vector2(1,3),24,Color("#67492f"),true,-1,true)
	draw_circle(seal,24,SEAL,true,-1,true)
	draw_arc(seal,19,0,TAU,40,Color("#c18e65"),1.6,true)
	var nib := PackedVector2Array([seal+Vector2(-9,8),seal+Vector2(-6,-4),seal+Vector2(10,-12),seal+Vector2(7,1)])
	draw_colored_polygon(nib,Color("#cf9e71"))
	draw_line(seal+Vector2(-11,12),seal+Vector2(5,-5),SEAL,1.5,true)
	if curl > 0.01:
		var lip := (fold_top + fold_left) * 0.5 - Vector2(43, 42) * curl
		var flap := PackedVector2Array([fold_top, lip, fold_left])
		draw_colored_polygon(flap,Color("#f3dfb8"))
		draw_polyline(flap,Color("#a48863"),1.4,true)
	# Brass heads cast an offset shadow while still above the surface.
	for i in 2:
		var depth: float = pins[i]
		if depth <= 0.001:
			continue
		var at := Vector2(45 if i == 0 else 955,41)
		draw_circle(at,9,Color(0.23,0.16,0.11,depth*.7),true,-1,true)
		at.y -= (1-depth)*23
		draw_circle(at,9,Color("#534337",depth),true,-1,true)
		draw_circle(at-Vector2(1,2),7,Color("#b99a66",depth),true,-1,true)
		draw_line(at-Vector2(4,-2),at+Vector2(4,-2),Color("#66503a",depth),2,true)
