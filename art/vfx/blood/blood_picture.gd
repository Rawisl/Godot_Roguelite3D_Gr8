class_name BloodPicture
extends MeshInstance3D
## A picture made of one mesh that runs for its time and is gone. The blood effects build on it: they say how long they
## run and show themselves at a share of it. Runs on arena time.

var seconds := 1.0
var age := 0.0


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


## Hangs it in the tree at a point of the world, in the colours of a look, and shows its first moment.
func begin(parent: Node, at: Vector3, look: DemonFxLook) -> void:
	parent.add_child(self)
	global_position = at
	if look != null:
		look.paint(self)
	show_at(0.0)


## share runs from 0 to 1 over its time. Override.
func show_at(_share: float) -> void:
	pass


func _process(delta: float) -> void:
	age += delta * TimeManager.arena_scale_for(self)
	if age >= seconds:
		queue_free()
		return
	show_at(age / seconds)


func put(param: StringName, value: Variant) -> void:
	ShaderParams.set_param(self, param, value)


## A flat square on the ground that many metres to each side of its middle.
static func ground_mesh(metres: float) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * metres * 2.0
	return plane
