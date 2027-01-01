extends Node3D
## Look of the cave monsters put together from the team's KayKit models: a base character, parts
## hidden or borrowed from another, and what it carries. Built in _ready, before Enemy looks for the
## AnimationPlayer and joins the skinned parts.

const CHARS := "res://contents/assets/characters/"
const SKELETONS := CHARS + "enemy and boss/characters/gltf/"
const SKELETON_ITEMS := CHARS + "enemy and boss/assets/gltf/"
const HEROES := CHARS + "commander/Characters/gltf/"
const HERO_ITEMS := CHARS + "commander/Assets/gltf/"
const ANIMS := CHARS + "additional animations/Animations/gltf/Rig_%s/Rig_%s_%s.glb"
const ARCHER_MODEL := CHARS + "enemy and boss/archer_model.tscn"
const MATERIAL := preload("res://contents/assets/characters/enemy and boss/textures/skeleton_material_B.tres")
const TEXTURE := "res://levels/cave/enemies/textures/%s.png"
const Dress := preload("res://levels/cave/enemies/skeleton_dress.gd")
const MonsterModel := preload("res://levels/cave/enemies/cave_monster_model.gd")
const Kit := preload("res://levels/cave/cave_kit.gd")
const Growths := preload("res://levels/cave/enemies/boss_growths.gd")
const Breaks := preload("res://levels/cave/enemies/giant_clips.gd")

const TEAL := Color(0.35, 0.95, 1.0)
const AMBER := Color(1.0, 0.55, 0.12)
## The two-headed bosses: the colour of their eyes.
const BOSS_EYES := {&"jailer": Color("ffb257"), &"shield": Color(1, 1, 1), &"priest": Color("c58cff")}
## Where the archer sits on the spider, in this model's space.
const SADDLE := Vector3(0.0, 0.42, -0.12)

## ice_giant, armour, barbarian, mage, ice_bones or rider.
@export var kind: StringName = &""
## Which boss a two-headed giant is: jailer, shield or priest; empty is the plain giant.
@export var variant: StringName = &""

## One material per picture, tint and glow, shared by every unit.
static var _materials: Dictionary = {}
## Each two-headed boss's armour break, baked once.
static var _breaks: Dictionary = {}
## Heads, eyes and flames made one mesh each, the same for every unit.
static var _welded: Dictionary = {}
static var _lights: Dictionary = {}

var _body: Node3D
var _time := 0.0
## Per side of the two-headed giant (0 left of the screen, 1 right), the meshes of that head.
var _heads: Array = [[], []]


func _ready() -> void:
	# Only the armour floats.
	set_process(kind == &"armour")
	match kind:
		&"ice_giant":
			_ice_giant()
		&"armour":
			_armour()
		&"barbarian":
			_barbarian()
		&"mage":
			_mage()
		&"ice_bones":
			_ice_bones()
		&"rider":
			_rider()


## Breaks one of the giant's heads off and returns where it was.
func shatter_head(side: int) -> Vector3:
	var at := global_position + Vector3.UP * 3.0
	for mesh: MeshInstance3D in _heads[side]:
		if mesh.visible:
			at = mesh.global_transform * mesh.get_aabb().get_center()
		mesh.visible = false
	return at


## A copy of one of the giant's heads that hangs in no skeleton, its middle on the origin and as big as it is worn.
func copy_head(side: int) -> Node3D:
	var copy := Node3D.new()
	var middle := head_position(side)
	for mesh: MeshInstance3D in _heads[side]:
		var part := MeshInstance3D.new()
		part.mesh = mesh.mesh
		part.material_override = mesh.material_override
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.transform = Transform3D(mesh.global_basis, mesh.global_position - middle)
		copy.add_child(part)
	return copy


## Middle of one of the giant's heads.
func head_position(side: int) -> Vector3:
	var mesh := _heads[side][0] as MeshInstance3D
	return mesh.global_transform * mesh.get_aabb().get_center()


## Takes the archer off the dead spider: the unit that drops in its place is on foot.
func drop_rider() -> void:
	var rider := get_node_or_null(^"Rider") as Node3D
	if rider != null:
		rider.visible = false


func _process(delta: float) -> void:
	_time += delta
	_body.position.y = 0.3 + sin(_time * 2.2) * 0.08


# The monsters.

func _ice_giant() -> void:
	var path := SKELETONS + "Skeleton_Golem.glb"
	_base(path, "Large", {"general": "General", "move": "MovementBasic", "melee": "CombatMelee"})
	_hide(["Head", "Jaw", "Eyes"])
	var skeleton := _skeleton()
	_stand_tall(3.4)
	var width := _width(path, "Skeleton_Golem_Head")
	var neck := Dress._bone_in_model(self, skeleton, "head").origin
	var skin := TEXTURE % ("ice_golem" if variant == &"" else "boss_" + variant)
	var bone := _material(skin, Color.WHITE, BOSS_EYES.get(variant, Color(0.75, 1.0, 1.0)), 0.55)
	for side in 2:
		var way := -1.0 if side == 0 else 1.0
		var move := _lean(neck, way, Vector3(width * 0.46, 0.0, 0.0), 0.24, 0.28, 0.88)
		var parts: Array[MeshInstance3D] = []
		for part: String in ["Head", "Jaw", "Eyes"]:
			parts.append(_piece(path, "Skeleton_Golem_" + part, "head", move))
		var head := _weld(parts, &"giant")
		# Enemy.JOINED_GEAR keeps them off the body by this name: each can be shattered alone.
		head.name = "Giant_Head%d" % side
		head.material_override = bone
		head.set_meta(&"painted", true)
		_heads[side].append(head)
	match variant:
		&"shield":
			# A wall of two shields, turned a little in and held out in front.
			for hand: Array in [["handslot.l", 1.0], ["handslot.r", -1.0]]:
				_carry(hand[0], "Skeleton_Shield_Large_A.gltf", 1.5, Basis(Vector3.UP, hand[1] * 0.45),
						Vector3(hand[1] * 0.12, 0.0, 0.34))
		&"priest":
			_carry("handslot.r", "Skeleton_Scythe.gltf", 1.3, Basis(Vector3.BACK, 0.12))
		_:
			var axe := Dress._grip(skeleton, "handslot.r", SKELETON_ITEMS + "Skeleton_Golem_Axe_Large.gltf")
			Dress._stand(self, axe, 0.9, Basis(Vector3.BACK, 0.55))
	_paint(func(_mesh: MeshInstance3D) -> Material: return bone)
	if variant != &"":
		Growths.dress(skeleton, self, variant)
		_add_break(skeleton)


## Gives a two-headed boss its own armour break, with each head on a neck of its own for it to move.
func _add_break(skeleton: Skeleton3D) -> void:
	var necks := {}
	# Head 0 is on its right.
	for side: Array in [[0, "neck_r"], [1, "neck_l"]]:
		var hold := Dress._attach(skeleton, "head")
		hold.name = "Neck%d" % side[0]
		var turn := Node3D.new()
		turn.name = "Turn"
		hold.add_child(turn)
		for mesh: MeshInstance3D in _heads[side[0]]:
			var placed := mesh.transform
			mesh.get_parent().remove_child(mesh)
			turn.add_child(mesh)
			mesh.transform = placed
		necks[side[1]] = turn
	if not _breaks.has(variant):
		var held: Array = ["l", "r"] if variant == &"shield" else ["r"]
		_breaks[variant] = Breaks.library(skeleton, _body, variant, necks, held)
	(_body.get_node(^"AnimationPlayer") as AnimationPlayer).add_animation_library(&"boss", _breaks[variant])


## A weapon or shield of the pack in a hand, in the boss's own colours, moved by push (this model's
## space).
func _carry(hand: String, file: String, size: float, tip: Basis, push := Vector3.ZERO) -> void:
	var item := Dress._grip(_skeleton(), hand, SKELETON_ITEMS + file)
	Dress._stand(self, item, size, tip)
	item.position += Dress._in_model(self, item.get_parent() as Node3D).basis.inverse() * push
	var painted := _material(TEXTURE % ("boss_%s_item" % variant), Color.WHITE, Color.BLACK, 0.45)
	for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = painted
		mesh.set_meta(&"painted", true)


func _armour() -> void:
	var path := HEROES + "Knight.glb"
	_base(path, "Medium", {"general": "General", "move": "MovementBasic", "melee": "CombatMelee"})
	_hide(["Head", "HelmetVisor", "LegLeft", "LegRight", "Cape"])
	var skeleton := _skeleton()
	_body.scale = Vector3.ONE * 0.95
	_body.position.y = 0.3
	var sword := Dress._grip(skeleton, "handslot.r", HERO_ITEMS + "sword_2handed.gltf")
	Dress._stand(self, sword, 1.0, Basis(Vector3.BACK, 0.5))
	Dress._grip(skeleton, "handslot.l", HERO_ITEMS + "shield_spikes.gltf")
	var steel := _material(TEXTURE % "armour_steel", Color.WHITE, Color.BLACK, 0.6)
	_paint(func(_mesh: MeshInstance3D) -> Material: return steel)

	var pose := Dress._bone_in_model(self, skeleton, "head")
	var hold := Dress._attach(skeleton, "head")
	if not _welded.has(&"armour_eyes"):
		var orb := _orb(0.085)
		_welded[&"armour_eyes"] = Dress.weld([-0.17, 0.17].map(func(x: float) -> Array:
			return [orb, Transform3D(Basis(), Vector3(x, 0.4, 0.4)), null]))
		var kit := Kit.new()
		kit.rod(Vector3(0, 0.95, 0), Vector3(-0.1, 0.05, -0.2), 0.3, 0.015, null)
		kit.rod(Vector3(0.18, 0.95, 0.05), Vector3(0.32, 0.4, -0.1), 0.12, 0.006, null)
		kit.rod(Vector3(-0.2, 0.95, 0), Vector3(-0.38, 0.45, -0.2), 0.12, 0.006, null)
		_welded[&"armour_flame"] = Dress.weld(Dress._pieces(kit, Dress.SHINE_CELL))
		_lights[&"armour_flame"] = kit.shine(Color(0.15, 0.7, 1.0), 1.4)
		kit.free()
		var shine := StandardMaterial3D.new()
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine.albedo_color = TEAL.lerp(Color.WHITE, 0.6)
		_lights[&"armour_eyes"] = shine
	var eyes := _lit(&"armour_eyes")
	hold.add_child(eyes)
	eyes.transform = pose.affine_inverse() * Transform3D(Basis(), pose.origin)
	var flame := _lit(&"armour_flame")
	flame.name = "Flame"
	add_child(flame)


func _barbarian() -> void:
	var path := HEROES + "Barbarian.glb"
	_base(path, "Medium", {"general": "General", "move": "MovementBasic", "melee": "CombatMelee"})
	_hide(["Head"])
	_stand_tall(2.1)
	_skull("Skeleton_Warrior", "Head", AMBER)
	var axe := Dress._grip(_skeleton(), "handslot.r", HERO_ITEMS + "axe_2handed.gltf")
	Dress._stand(self, axe, 1.0, Basis(Vector3.BACK, 0.6))
	_chill()


func _mage() -> void:
	var path := HEROES + "Mage.glb"
	_base(path, "Medium", {"general": "General", "move": "MovementBasic", "melee": "CombatMelee",
			"ranged": "CombatRanged"})
	_hide(["Head"])
	_stand_tall(1.85)
	_skull("Skeleton_Mage", "Skull", TEAL)
	var staff := Dress._grip(_skeleton(), "handslot.r", HERO_ITEMS + "staff.gltf")
	Dress._stand(self, staff, 1.0, Basis(Vector3.BACK, 0.1))
	_chill()


func _ice_bones() -> void:
	_base(SKELETONS + "Skeleton_Warrior.glb", "Medium", {"general": "General", "move": "MovementBasic",
			"melee": "CombatMelee"})
	_hide(["Cloak", "Helmet"])
	_stand_tall(1.75)
	var axe := Dress._grip(_skeleton(), "handslot.r", SKELETON_ITEMS + "Skeleton_Axe.gltf")
	Dress._stand(self, axe, 0.95, Basis(Vector3.BACK, 0.45))
	var bone := _material(TEXTURE % "ice_bones", Color.WHITE, Color(0.75, 1.0, 1.0), 0.55)
	_paint(func(_mesh: MeshInstance3D) -> Material: return bone)


## The spider comes first, so Enemy, which takes the first player it finds, drives it; the archer's only sits.
func _rider() -> void:
	var spider := MonsterModel.new()
	spider.name = "Mount"
	spider.monster = "Ice_Spider"
	spider.height = 1.0
	add_child(spider)
	var rider := (load(ARCHER_MODEL) as PackedScene).instantiate() as Node3D
	rider.name = "Rider"
	add_child(rider)
	Dress.apply(rider, &"cung_bang")
	rider.scale *= 0.85
	rider.position = SADDLE
	var player := rider.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not player.has_animation_library(&"sim"):
		player.add_animation_library(&"sim", load(ANIMS % ["Medium", "Medium", "Simulation"]))
	player.play(&"sim/Sit_Chair_Idle")


# Building blocks.

func _base(path: String, rig: String, libraries: Dictionary) -> void:
	_body = (load(path) as PackedScene).instantiate() as Node3D
	_body.name = "Body"
	add_child(_body)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	_body.add_child(player)
	player.owner = _body
	for library: String in libraries:
		player.add_animation_library(library, load(ANIMS % [rig, rig, libraries[library]]))
	player.play(&"general/Idle_A")
	player.advance(0.0)


func _skeleton() -> Skeleton3D:
	return _body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D


func _hide(parts: Array) -> void:
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		for part: String in parts:
			if mesh.name.ends_with(part):
				mesh.visible = false


## Scales the body so what shows of it stands height metres tall.
func _stand_tall(height: float) -> void:
	var low := INF
	var high := -INF
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if not mesh.visible:
			continue
		var box := Dress._in_model(self, mesh) * mesh.get_aabb()
		low = minf(low, box.position.y)
		high = maxf(high, box.end.y)
	_body.scale = Vector3.ONE * (height / (high - low))


## Where a head goes, in this model's space: moved aside, tipped and turned outward about the neck.
func _lean(neck: Vector3, side: float, shift: Vector3, tilt: float, turn: float, size: float) -> Transform3D:
	var basis := Basis(Vector3.BACK, -side * tilt) * Basis(Vector3.UP, side * turn)
	return Transform3D(basis.scaled_local(Vector3.ONE * size), neck + Vector3(side * shift.x, shift.y, shift.z)) \
			* Transform3D(Basis(), -neck)


## A copy of another character's piece on bone, moved by move (this model's space).
func _piece(path: String, part: String, bone: String, move: Transform3D) -> MeshInstance3D:
	var source := (load(path) as PackedScene).instantiate() as Node3D
	var mesh := source.find_child(part, true, false) as MeshInstance3D
	var skeleton := _skeleton()
	var bind := mesh.transform
	if not mesh.get_parent() is BoneAttachment3D:
		bind = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * bind
	var pose := Dress._bone_in_model(self, skeleton, bone)
	var hold := Dress._attach(skeleton, bone)
	mesh.get_parent().remove_child(mesh)
	mesh.owner = null
	mesh.skin = null
	hold.add_child(mesh)
	mesh.transform = pose.affine_inverse() * move * pose * bind
	source.free()
	return mesh


func _width(path: String, part: String) -> float:
	var source := (load(path) as PackedScene).instantiate() as Node3D
	var mesh := source.find_child(part, true, false) as MeshInstance3D
	var wide := mesh.get_aabb().size.x * Dress._in_model(self, _skeleton()).basis.get_scale().x
	source.free()
	return wide


## A skeleton's skull, jaw and eyes in place of the head taken off.
func _skull(family: String, skull: String, glow: Color) -> void:
	var parts: Array[MeshInstance3D] = []
	for part: String in [skull, "Jaw", "Eyes"]:
		parts.append(_piece(SKELETONS + family + ".glb", "%s_%s" % [family, part], "head", Transform3D.IDENTITY))
	var key := [&"skull", glow]
	if not _materials.has(key):
		var material := MATERIAL.duplicate() as ShaderMaterial
		Dress.light_eyes(material, glow, 1.6)
		_materials[key] = material
	var head := _weld(parts, StringName(family))
	head.material_override = _materials[key]
	head.set_meta(&"painted", true)


## Makes the first of some pieces on one bone all of them, and lets the others go. key: what they are, as every unit
## shares the mesh.
func _weld(parts: Array[MeshInstance3D], key: StringName) -> MeshInstance3D:
	var first := parts[0]
	if not _welded.has(key):
		var seen_from := Dress._in_model(self, first).affine_inverse()
		_welded[key] = Dress.weld(parts.map(func(part: MeshInstance3D) -> Array:
			return [part.mesh, seen_from * Dress._in_model(self, part), null]))
	first.mesh = _welded[key]
	for i in range(1, parts.size()):
		parts[i].get_parent().free()
	return first


func _lit(key: StringName) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _welded[key]
	node.material_override = _lights[key]
	return node


## The living adventurer's own colours, gone cold.
func _chill() -> void:
	_paint(func(mesh: MeshInstance3D) -> Material:
		var own := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		if own == null or own.albedo_texture == null:
			return mesh.material_override
		# The pack repeats its texture beside each model, "Mage_mage_texture.png" and "mage_texture.png": body and weapon
		# share one, or they could not be joined.
		return _material(own.albedo_texture.resource_path.get_file().trim_prefix("Mage_").trim_prefix("Barbarian_"),
				Color(0.55, 0.68, 0.86), Color.BLACK, 0.35,
				own.albedo_texture))


func _material(path: String, tint: Color, glow: Color, rim: float, texture: Texture2D = null) -> ShaderMaterial:
	var key := [path, tint, glow]
	if not _materials.has(key):
		var material := MATERIAL.duplicate() as ShaderMaterial
		material.set_shader_parameter(&"albedo_texture", texture if texture != null else load(path))
		material.set_shader_parameter(&"albedo_color", tint)
		material.set_shader_parameter(&"rim_strength", rim)
		if glow != Color.BLACK:
			Dress.light_eyes(material, glow, 1.4)
		_materials[key] = material
	return _materials[key]


## Gives every mesh of the body the material choose returns, but for those already painted.
func _paint(choose: Callable) -> void:
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta(&"painted"):
			continue
		mesh.material_override = choose.call(mesh)
		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, null)


func _orb(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh
