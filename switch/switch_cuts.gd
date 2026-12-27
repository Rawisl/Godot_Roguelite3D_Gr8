extends Node
## Switch builds only: what the game does less of there, to keep the frame rate up. All of it is set from outside.

## Thinking and collisions this many times a second, at most MOST_STEPS of them in one frame. The game's own 60 with 3
## steps could not keep up below 20 frames a second: the fight ran in slow motion and spent most of the frame on it.
const TICKS := 30
const MOST_STEPS := 2
## Share of its particles an effect keeps, and the least it keeps.
const PARTICLES := 0.5
const LEAST := 3
## Live particles over which the extras are left out.
const PARTICLE_LIMIT := 250

const TOWN := "res://levels/arena/town/townsfolk.gd"


func _ready() -> void:
	if not OS.has_feature("switch"):
		return
	Engine.physics_ticks_per_second = TICKS
	Engine.max_physics_steps_per_frame = MOST_STEPS
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_on_scene_changed)


## As it comes into the tree, before it is ready.
func _on_node_added(node: Node) -> void:
	if node is CPUParticles3D:
		if not node.has_meta(&"switch_cut"):
			node.set_meta(&"switch_cut", true)
			(node as CPUParticles3D).amount = _fewer((node as CPUParticles3D).amount)
	elif node is GPUParticles3D:
		(node as GPUParticles3D).amount_ratio = minf((node as GPUParticles3D).amount_ratio, PARTICLES)
	elif node is Node3D and node.get_script() != null and (node.get_script() as Script).resource_path == TOWN:
		_empty_town(node)
	elif node is CrowdAnimator:
		var crowd := node as CrowdAnimator
		crowd.poses_max = 14
		crowd.far_distance = 30.0
	elif node is CrowdTicks:
		(node as CrowdTicks).min_units = 10


## An effect kept and put back into the tree comes by again, so it is only cut the first time.
func _fewer(amount: int) -> int:
	return amount if amount <= LEAST else maxi(LEAST, roundi(amount * PARTICLES))


## Only the shopkeeper stays in the quarter behind the gate.
func _empty_town(town: Node) -> void:
	town.set(&"regulars", [] as Array[Dictionary])
	town.set(&"kids", [] as Array[Dictionary])
	town.set(&"workers", 0)
	town.set(&"gate_posts", [])
	town.set(&"garrison", &"nobody")


func _on_scene_changed() -> void:
	ParticleBudget.limit = mini(ParticleBudget.limit, PARTICLE_LIMIT)
