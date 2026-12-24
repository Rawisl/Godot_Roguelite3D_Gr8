extends MultiMeshInstance3D
## The net of the black apocalypse over the ground: a ring for every circle that will burst, lit layer by layer in the
## order they burst in, red until then and violet after. The marks of the blow stay what warns; this shows how they
## hang together. Runs on arena time.

const LOOK := preload("res://art/materials/demon_lord_ruin.tres")
const LAYERS := 3
const GONE_TIME := 0.7
const LIFT := 0.09

var _age := 0.0
var _windup := 1.0
var _stagger := 0.2
var _cut := false


## In the tree already. spots is DemonLord.ruin_spots(); each layer bursts windup after its turn, stagger apart.
func spread(spots: Array[Array], radius: float, windup: float, stagger: float, look: DemonFxLook) -> void:
	name = "Ruin"
	_windup = windup
	_stagger = stagger
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	extra_cull_margin = 2.0
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.1
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = spots.size()
	for i in spots.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, (spots[i][0] as Vector3) + Vector3.UP * LIFT))
		multimesh.set_instance_custom_data(i, Color(spots[i][1], randf(), 0.0, 0.0))
	look.paint(self)
	_show()


func put_out() -> void:
	_cut = true


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _cut or _age >= _windup + _stagger * (LAYERS - 1) + GONE_TIME:
		queue_free()
		return
	_show()


func _show() -> void:
	var due := Vector3.ZERO
	var gone := Vector3.ZERO
	for layer in LAYERS:
		var since := _age - _stagger * layer
		due[layer] = clampf(since / _windup, 0.0, 1.0)
		gone[layer] = clampf((since - _windup) / GONE_TIME, 0.0, 1.0)
	ShaderParams.set_param(self, &"due", due)
	ShaderParams.set_param(self, &"gone", gone)
	ShaderParams.set_param(self, &"clock", _age)
