extends "res://art/cards/portraits/portrait_studio.gd"
## Photographs every sword for its icon (art/icons/weapons), from the same model the fox carries, what lies on its
## blade included, with the studio of the card portraits; and once more standing upright, without the frame, for the
## round weapon button of the HUD (art/icons/weapons/round). Run it with a window, not headless, whenever a sword's
## look changes; names after -- take only those:
##   godot --path . res://tools/weapons/icon_studio.tscn -- burn frost

const ICONS := "res://art/icons/weapons/%s_icon.png"
const ROUND := "res://art/icons/weapons/round/%s_round.png"
const FOX := "res://contents/assets/characters/fox_commander/fox_commander_model.tscn"
## Weapon id -> name of its picture, the middle and the edge of what lies behind it, and how strong the lamps are.
const SHOTS := {
	&"sword_base": ["base", Color("#7b8496"), Color("#2b2f3a"), 1.0],
	&"burn": ["burn", Color("#7a2f1c"), Color("#25100f"), 1.0],
	&"frost": ["frost", Color("#3767a8"), Color("#12213f"), 1.0],
	&"chain_lightning": ["chain", Color("#5a3f9c"), Color("#1c1438"), 1.0],
	&"rampage": ["rampage", Color("#e8543f"), Color("#5a0f1c"), 1.7],
	&"swift": ["swift", Color("#2f8f7f"), Color("#0f2f30"), 0.5],
}
const SIDE := 256
const ROUND_SIDE := 192
## Times the size of the icon it is drawn at, then made smaller.
const FINE := 4
const GOLD := Color("#b58328")
const GOLD_LIGHT := Color("#efce4a")
const GOLD_DARK := Color("#7d5316")
## The frame's width and corners, in pixels of the icon.
const BAND := 25.0
const CORNER := 38.0
## Share of the picture the sword fills, and seconds until what lies on its blade has settled.
const FILLS := 0.88
const SETTLES := 1.1
## Share of the button's width the upright sword fills.
const ROUND_FILLS := 0.82
## Degrees a sword turns round its own blade, how far above its grip the twin blades cross, in metres, and how far they
## lean apart on the button.
const TURNS := 24.0
const CROSS := 0.5
const TWINS_LEAN := 36.0

var _sheet: SubViewport
var _back: GradientTexture2D
## Every lamp of the studio and its own strength.
var _lamps: Dictionary[DirectionalLight3D, float] = {}


func _ready() -> void:
	var inner := roundi((SIDE - BAND * 2.0) * FINE)
	size = Vector2i(inner, inner)
	_build_studio()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0.0, 0.0, 8.0)
	for lamp: DirectionalLight3D in _viewport.find_children("*", "DirectionalLight3D", true, false):
		_lamps[lamp] = lamp.light_energy
	_build_back()
	_build_sheet(float(inner))
	for id: StringName in SHOTS:
		if OS.get_cmdline_user_args().is_empty() or String(id) in OS.get_cmdline_user_args():
			await _shoot(id)
	get_tree().quit()


## A sheet behind the sword, light in the middle; what glows on a blade needs something solid behind it.
func _build_back() -> void:
	_back = GradientTexture2D.new()
	_back.fill = GradientTexture2D.FILL_RADIAL
	_back.fill_from = Vector2(0.5, 0.5)
	_back.fill_to = Vector2(1.0, 0.95)
	_back.width = 512
	_back.height = 512
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = _back
	var quad := QuadMesh.new()
	quad.material = paint
	var sheet := MeshInstance3D.new()
	sheet.name = "Back"
	sheet.mesh = quad
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position.z = -12.0
	_camera.add_child(sheet)


## The gold frame and the picture in it.
func _build_sheet(inner: float) -> void:
	_sheet = SubViewport.new()
	_sheet.size = Vector2i(SIDE, SIDE) * FINE
	_sheet.transparent_bg = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sheet)
	var whole := Rect2(Vector2.ZERO, Vector2(SIDE, SIDE) * FINE)
	_panel(whole, GOLD, GOLD_LIGHT, 2.5, CORNER)
	_panel(whole.grow(-2.5 * FINE), Color.TRANSPARENT, GOLD_DARK, 1.5, CORNER - 2.5)
	var hole := Rect2(Vector2.ONE * BAND * FINE, Vector2.ONE * inner)
	_panel(hole.grow(4.0 * FINE), GOLD_DARK, GOLD_LIGHT, 2.0, CORNER - BAND + 6.0)
	var mask := _panel(hole, Color.BLACK, Color.BLACK, 0.0, CORNER - BAND + 2.0)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var picture := TextureRect.new()
	picture.texture = _viewport.get_texture()
	picture.size = hole.size
	mask.add_child(picture)


func _panel(rect: Rect2, fill: Color, border: Color, width: float, corner: float) -> Panel:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.draw_center = fill.a > 0.0
	style.border_color = border
	style.set_border_width_all(roundi(width * FINE))
	style.set_corner_radius_all(roundi(corner * FINE))
	style.corner_detail = 16
	var panel := Panel.new()
	panel.add_theme_stylebox_override(&"panel", style)
	panel.position = rect.position
	panel.size = rect.size
	_sheet.add_child(panel)
	return panel


func _shoot(id: StringName) -> void:
	var shot: Array = SHOTS[id]
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([shot[1], shot[2]])
	_back.gradient = gradient
	for lamp: DirectionalLight3D in _lamps:
		lamp.light_energy = _lamps[lamp] * float(shot[3])
	var swords := _swords(id)
	for sword in swords:
		var lean := Node3D.new()
		_stage.add_child(lean)
		lean.add_child(sword)
		sword.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(TURNS)), Vector3.ZERO)
	_lean(45.0)
	await _settle(false)
	_save(_sheet, SIDE, ICONS % shot[0])
	_lean(TWINS_LEAN if swords.size() > 1 else 0.0)
	await _settle(true)
	_save(_viewport, ROUND_SIDE, ROUND % shot[0])
	print("Icon of %s" % id)
	for lean in _stage.get_children():
		lean.free()


## The sword leans to the right; the second of the twins as far to the left, across the first and behind it.
func _lean(degrees: float) -> void:
	for i in _stage.get_child_count():
		var lean := _stage.get_child(i) as Node3D
		lean.rotation_degrees.z = -degrees if i == 0 else degrees
		lean.position = lean.basis * Vector3.DOWN * CROSS + Vector3.FORWARD * 0.3 * i if _stage.get_child_count() > 1 else Vector3.ZERO


## Frames it and waits until what lies on the blade has caught up with it.
func _settle(in_circle: bool) -> void:
	await get_tree().process_frame
	_fit(in_circle)
	await get_tree().create_timer(SETTLES).timeout
	for i in 3:
		await RenderingServer.frame_post_draw


func _save(from: SubViewport, side: int, path: String) -> void:
	var image := from.get_texture().get_image()
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	image.save_png(path)


## The models it is made of: two for the twin blades. The plain sword is part of the fox.
func _swords(id: StringName) -> Array[Node3D]:
	var data := load("res://data/weapons/%s.tres" % id) as WeaponData
	if data.model == null:
		var fox := (load(FOX) as PackedScene).instantiate()
		var plain := fox.find_child("FoxSword", true, false) as Node3D
		plain.owner = null
		plain.get_parent().remove_child(plain)
		fox.free()
		return [plain]
	var sword := data.model.instantiate() as Node3D
	var other := sword.get_node_or_null(^"OffHand") as Node3D
	if other == null:
		return [sword]
	other.owner = null
	sword.remove_child(other)
	return [sword, other]


## Moves and sizes the camera so every sword stands in the middle and fills the picture, or a circle in it.
func _fit(in_circle: bool) -> void:
	var points := PackedVector2Array()
	for node in _stage.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.get_parent() is SwordBlade or part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at := part.global_transform * point
				points.append(Vector2(at.x, at.y))
	var box := Rect2(points[0], Vector2.ZERO)
	for point in points:
		box = box.expand(point)
	_camera.size = maxf(box.size.x, box.size.y) / FILLS
	if in_circle:
		var reach := 0.0
		for point in points:
			reach = maxf(reach, point.distance_to(box.get_center()))
		_camera.size = reach * 2.0 / ROUND_FILLS
	_camera.position = Vector3(box.get_center().x, box.get_center().y, 8.0)
	(_camera.get_node(^"Back") as Node3D).scale = Vector3.ONE * _camera.size
