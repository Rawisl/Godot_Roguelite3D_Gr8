extends RefCounted
## The events of the cave's chapters: which wave carries which. A wave that brings a boss has none.

## Every cocoon of the wave splits at once.
const BURST := &"burst"
## A swarm of bats drops on the towers.
const BATS := &"bats"
## Bombers rush out of the demon gate together.
const BOMBS := &"bombs"
## Three cocoons, holding most of the wave.
const DENSE := &"dense"

const EVENTS: Dictionary[int, StringName] = {4: BATS, 5: BURST, 8: BATS, 11: BOMBS, 14: BATS, 16: DENSE, 17: DENSE}
## Seconds into the wave that the bombers rush, how many, and the seconds between two of them.
const BOMB_DELAY := 12.0
const BOMB_COUNT := 7
const BOMB_GAP := 0.35
const BURST_HATCH := 14.0


static func of_wave(wave: int) -> StringName:
	return EVENTS.get(wave, &"")


## Events said in the middle of the screen as they come. The bats, the cocoons that split at once
## and the thick cocoons say nothing: the bestiary tells them, and the field shows them.
const ANNOUNCED: Array[StringName] = [BOMBS]


## Says what is coming, in the middle of the screen, for the events that need warning.
static func announce(event: StringName) -> void:
	if event in ANNOUNCED:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T1), StringName("cave.event." + event), {})
