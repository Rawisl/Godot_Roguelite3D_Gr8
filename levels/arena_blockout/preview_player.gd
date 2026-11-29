extends CharacterBody3D

const IDLE_ANIMATION: StringName = &"general/Idle_A"
const RUN_ANIMATION: StringName = &"move/Running_A"

@export_range(0.1, 20.0, 0.1) var move_speed: float = 7.5

@onready var visual: Node3D = $Visual
@onready var animation_player: AnimationPlayer = %Visual.get_node(^"Fox/FoxAnimationPlayer")


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var direction := Vector3(input.x, 0.0, input.y)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var basis := camera.global_basis
		var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
		var back := Vector3(basis.z.x, 0.0, basis.z.z).normalized()
		direction = right * input.x + back * input.y
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

	if not direction.is_zero_approx():
		var facing := atan2(direction.x, direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, facing, 1.0 - exp(-14.0 * delta))

	var actual_velocity := get_real_velocity()
	var moving := Vector2(actual_velocity.x, actual_velocity.z).length_squared() > 0.04
	var animation := RUN_ANIMATION if moving else IDLE_ANIMATION
	if animation_player.current_animation != animation:
		animation_player.play(animation, 0.15)
