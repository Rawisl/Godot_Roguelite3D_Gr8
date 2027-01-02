extends Node3D
## Spores clinging to the commander while its skills are locked: lumps stuck to the body, dripping,
## and the seconds left over its head. Gone when the lock is.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const SPORES := Color(0.92, 0.64, 0.1)
const SAP := Color(1.0, 0.9, 0.48)

var _label: Label3D
var _lumps: Array[MeshInstance3D] = []
var _clock := 0.0


## Locks the commander's skills for seconds and shows it.
static func cling(prey: Node3D, seconds: float) -> void:
	if prey == null or not prey.has_method(&"silence"):
		return
	prey.silence(seconds)
	# The stand-in of a player on a co-op server: that player's own machine shows it.
	if prey.get(&"silenced_left") == null:
		return
	if prey.get_node_or_null(^"SporeGoo") != null:
		return
	var goo: Node3D = new()
	goo.name = "SporeGoo"
	prey.add_child(goo)


## Wet and lit, so a lump reads as a lump.
static func skin(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.35
	return material


func _ready() -> void:
	for i in 7:
		var lump := SphereMesh.new()
		lump.radius = randf_range(0.08, 0.14)
		lump.height = lump.radius * 2.0
		lump.radial_segments = 8
		lump.rings = 4
		var piece := Fx.Cave._mesh(self, lump, skin(SPORES if i % 3 else SAP))
		var turn := TAU * i / 7.0 + randf()
		piece.position = Vector3(cos(turn) * 0.36, randf_range(0.35, 1.6), sin(turn) * 0.36)
		_lumps.append(piece)
	var drips := Fx.rising(0.5, 12, SPORES, 0.6, 0.12)
	drips.gravity = Vector3.DOWN * 3.0
	drips.position.y = 1.2
	add_child(drips)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.pixel_size = 0.006
	_label.font_size = 40
	_label.outline_size = 14
	_label.modulate = Color(1.0, 0.86, 0.45)
	_label.position.y = 3.0
	add_child(_label)


func _process(delta: float) -> void:
	var left: float = get_parent().get(&"silenced_left")
	if left <= 0.0:
		queue_free()
		return
	_clock += delta
	for i in _lumps.size():
		var swell := 1.0 + 0.22 * sin(_clock * 7.0 + i * 1.7)
		_lumps[i].scale = Vector3(swell, 2.0 - swell, swell)
	_label.text = "%s  %.1f" % [tr(&"inferno.silenced"), left]
