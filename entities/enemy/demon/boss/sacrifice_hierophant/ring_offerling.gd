class_name RingOfferling
extends Offerling
## An offerling the Sacrifice Hierophant raised: it goes to the priest's ring, wherever that has moved to, and gives
## its blood there. Once the priest is gone it is an offerling like any other.

signal offered(at: Vector3)

var keeper: Node3D
## Metres from the priest it kneels at.
var touch := 3.0


func _run_errand(delta: float) -> bool:
	if not _has_keeper():
		return super(delta)
	if walk_to(keeper.global_position, touch):
		start_cast()
	return true


func _has_keeper() -> bool:
	return is_instance_valid(keeper) and keeper.get(&"is_dead") != true


func _on_cast_done() -> void:
	if not _has_keeper():
		super()
		return
	var at := global_position
	if cull(&"OFFERED"):
		offered.emit(at)
