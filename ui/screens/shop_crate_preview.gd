extends Control

const SHOP := preload("res://ui/screens/meta_shop.tscn")
const ROOM := preload("res://contents/assets/environment/menu_room/menu_room.glb")
const OAK := preload("res://ui/icons/wood/settings_oak.png")
const MODELS := [
	preload("res://contents/assets/fortress/fortress_model.tscn"), ROOM,
	preload("res://contents/assets/characters/commander/Assets/gltf/shield_round_color.gltf"),
	preload("res://contents/assets/characters/commander/Assets/gltf/axe_1handed.gltf")]
## The shop items the crates stand for, in crate order; names and first prices come from them.
const ITEMS: Array[ShopItem] = [
	preload("res://data/config/meta_shop/fort_hp.tres"), preload("res://data/config/meta_shop/gold_pct.tres"),
	preload("res://data/config/meta_shop/cmd_hp.tres"), preload("res://data/config/meta_shop/emg_repair.tres")]
@export_group("Colours")
## Main crate planks.
@export var crate_wood := Color("#bb9468")
## Light rim planks of the crate.
@export var crate_rim := Color("#ffdda3")
## Dark inner planks of the crate.
@export var crate_dark := Color("#86613e")
## Item name labels.
@export var label_text := Color("#fff1cb")
## Page button background.
@export var button_fill := Color("#543b2a")
## Page button border.
@export var button_border := Color("#c5a470")
## Metal of the coin models.
@export var coin_metal := Color("#b67e32")
@export_group("")

var page := 0
var world := Node3D.new()
var goods := Node3D.new()
var labels: Array[Label] = []
var previous := Button.new()
var next := Button.new()

func timber(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = OAK
	mat.albedo_color = color
	return mat

func plank(at: Vector3, dimensions: Vector3, surface: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	part.mesh = box
	part.material_override = surface
	part.position = at
	world.add_child(part)

func _ready() -> void:
	var shop := SHOP.instantiate()
	add_child(shop)
	var old_panel: Control = shop.get_node("%Panel")
	old_panel.hide()
	var table := SubViewportContainer.new()
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.stretch = true
	old_panel.get_parent().add_child(table)
	old_panel.get_parent().move_child(table,old_panel.get_index())
	var vp := SubViewport.new()
	vp.own_world_3d = true
	table.add_child(vp)
	vp.add_child(world)
	world.add_child(goods)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 10
	cam.position = Vector3(0,12,0)
	cam.rotation.x = -PI/2
	world.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-35,0)
	light.light_energy = 0.85
	light.shadow_enabled = true
	world.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.4
	cam.environment = env
	var wood := timber(crate_wood)
	var rim := timber(crate_rim)
	var dark := timber(crate_dark)
	for i in range(-8,9):
		plank(Vector3(0,-0.24,i*0.65),Vector3(10,0.35,0.64),wood)
	for x: float in [-2.1,2.1]:
		for slat in 7:
			plank(Vector3(x,0.02,-1.65+slat*0.55),Vector3(3.65,0.12,0.525),dark)
		for side: float in [-1,1]:
			plank(Vector3(x+side*1.81,0.28,0),Vector3(0.16,0.6,4.05),rim)
			plank(Vector3(x,0.28,side*1.99),Vector3(3.79,0.6,0.16),rim)
	for i in 2:
		var label := Label.new()
		table.add_child(label)
		label.anchor_left = 0.29 + i*0.42
		label.anchor_right = label.anchor_left
		label.anchor_top = 0.5
		label.anchor_bottom = 0.5
		label.offset_top = 80
		label.offset_left = -170
		label.offset_right = 170
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color",label_text)
		label.add_theme_constant_override("outline_size",8)
		label.add_theme_font_size_override("font_size",27)
		labels.append(label)
	for button: Button in [previous,next]:
		table.add_child(button)
		var right := button == next
		button.text = "›" if right else "‹"
		button.anchor_left = 1 if right else 0
		button.anchor_right = button.anchor_left
		button.anchor_top = 0.5
		button.anchor_bottom = 0.5
		button.offset_top = -38
		button.offset_bottom = 38
		button.offset_left = -68 if right else 0
		button.offset_right = 0 if right else 68
		var skin := StyleBoxFlat.new()
		skin.bg_color = button_fill
		skin.border_color = button_border
		skin.set_border_width_all(3)
		button.add_theme_stylebox_override("normal",skin)
		button.pressed.connect(show_page.bind(1 if right else 0))
	show_page(0)
	if "--capture-crates" in OS.get_cmdline_user_args():
		for i in 2:
			show_page(i)
			await get_tree().create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://.godot/crates-%d.png" % i)
		get_tree().quit()

func show_page(index: int) -> void:
	page = index
	previous.visible = index > 0
	next.visible = index == 0
	for child in goods.get_children():
		goods.remove_child(child)
		child.queue_free()
	for slot in 2:
		var item := index*2+slot
		var shop_item: ShopItem = ITEMS[item]
		labels[slot].text = "%s\n%s" % [tr(shop_item.name_key), UiFormat.tr_fmt(&"shop.price", {"cost": shop_item.get_next_cost(0)})]
		var model := MODELS[item].instantiate() as Node3D
		if item == 1:
			var pile := Node3D.new()
			for i in 7:
				var coin := MeshInstance3D.new()
				coin.mesh = model.find_child("Coin_Floor0",true,false).mesh
				var metal := StandardMaterial3D.new()
				metal.albedo_color = coin_metal
				coin.material_override = metal
				pile.add_child(coin)
				var diameter := coin.get_aabb().size.x
				coin.position = Vector3(cos(i*2.4),0.1*i,sin(i*2.4))*diameter*sqrt(i)*0.45
			model.free()
			model = pile
		if item == 0:
			model.rotation_degrees = Vector3(-30,45,0)
		if item >= 2:
			model.rotation_degrees = Vector3(-82,0,25)
		goods.add_child(model)
		var bounds := AABB()
		var first := true
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		var factor := 2.65/maxf(bounds.size.x,bounds.size.z)
		model.scale *= factor
		model.position = Vector3(-2.1+slot*4.2,0.15,-0.36)-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
