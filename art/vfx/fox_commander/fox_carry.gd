class_name FoxCarry
extends Resource
## How the fox carries a sword while it runs and stands: how much its steps bounce (FoxBodySway), how the body is
## held and where the arms are (FoxSwordCarry). Each sword names its own in its model (SwordBlade.carry); the
## values here are the plain sword's. Angles are in degrees around the fox's own axes: x forward and down, y to its
## left, z to its right side down.

## FREE leaves the arms to the clips; DRAGGED holds the grip with both hands at the right hip, the blade behind with
## its tip on the ground; SWEPT_BACK stretches both arms out behind, a blade in each hand, only while it runs.
enum Arms { FREE, DRAGGED, SWEPT_BACK }

@export_group("Steps")
## Metres the body rises between two steps. It is never pushed down, so the feet stay above the ground.
@export var bounce := 0.05
## Metres the chest and the head sink into each landing.
@export var landing_dip := 0.022
@export var landing_nod := 4.0
@export var hip_turn := 9.0
@export var shoulder_turn := 15.0
## The hips tip over the leg that carries the body.
@export var hip_tip := 5.0
@export var left_arm_swing := 20.0
@export var right_arm_swing := 4.0
## Turn of the sword hand that keeps the blade off the ground as the arm swings back.
@export var wrist_lift := 10.0
@export var leg_swing := 9.0
@export var tail_swing := 17.0
@export var tail_lift := 9.0

@export_group("Body")
## Turn of the hips and of the chest on them, in a run and standing. The head keeps looking ahead.
@export var run_hips := Vector3.ZERO
@export var run_chest := Vector3.ZERO
@export var idle_hips := Vector3.ZERO
@export var idle_chest := Vector3.ZERO
## Metres the body is lower.
@export var crouch := 0.0

@export_group("Arms")
@export var arms := Arms.FREE
## DRAGGED: where the right hand is, in metres from between the fox's feet; the left one holds on hand_gap ahead of it.
@export var grip := Vector3(-0.3, 0.46, 0.1)
@export var hand_gap := 0.13
## DRAGGED: degrees from straight behind to its right the blade lies at, and the least and most it swings to in turns.
@export var behind := 14.0
@export var behind_range := Vector2(2.0, 48.0)
## DRAGGED: metres the middle of the tip is above the ground, and the way the cutting edge looks.
@export var tip_height := 0.05
## SWEPT_BACK: the way of the left arm and of the blade in it; the right ones are their mirror image.
@export var arm_way := Vector3(0.3, 0.05, -1.0)
@export var blade_way := Vector3(0.45, 0.1, -1.0)
## The way the cutting edge looks: of the dragged sword, or of the left blade.
@export var edge := Vector3(0.0, -1.0, 0.0)
