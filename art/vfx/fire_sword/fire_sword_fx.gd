class_name FireSwordFx
extends SwordFx
## The fire sword (Xích Tiêu Kiếm): cuts of fire, a star at the raised blade's tip, and a great cut of fire that
## the last blow sends ahead (FireWave) over the ground it sets on fire (BurningGround). Taken in hand, it catches
## fire (FireIgnite).

@onready var _wave := $Wave as FireWave
@onready var _ignite := $Ignite as FireIgnite
@onready var _ignite_audio := $IgniteSound as AudioStreamPlayer


func take_up(held: SwordBlade, other: SwordBlade = null) -> void:
	super(held, other)
	_ignite.play(held)
	_sound(_ignite_audio)
	_shine(last_light * 0.6, held.middle())
