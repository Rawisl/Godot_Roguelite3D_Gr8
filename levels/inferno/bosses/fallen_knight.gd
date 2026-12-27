extends "res://levels/inferno/enemies/inferno_enemy.gd"
## A knight Tàn Kỳ calls up: it climbs out of the ash, then fights as any of the horde.

const RISE := 1.4
const DEPTH := 2.7

var _rising := RISE


func _ready() -> void:
	super()
	var glow := ShaderMaterial.new()
	glow.shader = Shader.new()
	glow.shader.code = preload("res://levels/inferno/bosses/boss_stage.gd").GHOST
	for mesh: GeometryInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = glow
	play_anim(&"rise")
	$Model.position.y = -DEPTH


func _physics_process(delta: float) -> void:
	if _rising > 0.0 and not is_dead:
		_rising -= delta * TimeManager.arena_scale_for(self)
		$Model.position.y = -DEPTH * pow(clampf(_rising / RISE, 0.0, 1.0), 2.0)
		if _rising <= 0.0:
			_play_locomotion_anim()
		return
	super(delta)
