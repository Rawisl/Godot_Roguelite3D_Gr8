class_name PillarShield
extends MeshInstance3D
## The purple ward round a Hazard pillar whose turn to break has not come. Every shield shares one
## mesh, texture and material. The material has the flags of the pillar's warning strip, so it brings
## no new shader to compile on the web; no light, no shadow.

const COLOR := Color(0.66, 0.3, 1.0, 1.0)
## Clear of the pillar's bones and of the HurtBox.
const RADIUS := HazardPillar.RADIUS + 0.3
## Height of the dome above the top of the pillar.
const HEADROOM := 0.45
const SPIN_SPEED := 0.6
const TEXTURE_SIZE := 128

static var _material: StandardMaterial3D
static var _meshes: Dictionary = {}  # height -> CapsuleMesh


## pillar_height: what the shield has to cover, floor to top.
static func make(pillar_height: float, colour: Color = COLOR) -> PillarShield:
	var shield := PillarShield.new()
	shield.name = "Shield"
	var height := maxf(pillar_height + HEADROOM, RADIUS * 2.0)
	shield.mesh = _mesh_for(height)
	shield.position.y = height * 0.5
	shield.material_override = _shared_material()
	# Shared by every shield, and kept between runs: the map's colour is set each time.
	_material.albedo_color = colour
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.visible = false
	return shield


func _process(delta: float) -> void:
	if visible:
		rotate_y(delta * SPIN_SPEED)


static func _mesh_for(height: float) -> CapsuleMesh:
	if not _meshes.has(height):
		var capsule := CapsuleMesh.new()
		capsule.radius = RADIUS
		capsule.height = height
		capsule.radial_segments = 16
		capsule.rings = 4
		_meshes[height] = capsule
	return _meshes[height]


static func _shared_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.albedo_color = COLOR
		_material.albedo_texture = _lattice()
		_material.uv1_scale = Vector3(3.0, 2.0, 1.0)
	return _material


## A faint fill crossed by brighter diagonals: a ward, readable at the room camera's distance.
static func _lattice() -> ImageTexture:
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half := TEXTURE_SIZE / 2
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var a := posmod(x + y, half)
			var b := posmod(x - y, half)
			var away := mini(mini(a, half - a), mini(b, half - b))
			var line := clampf(1.0 - away / 4.0, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, lerpf(0.16, 0.7, line)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
