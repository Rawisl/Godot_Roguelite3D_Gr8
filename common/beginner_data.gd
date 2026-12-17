class_name BeginnerData
extends Resource
## Numbers of the beginner run: the guided waves 1 to last_wave of a new account's first run. The values
## are all in data/config/beginner_run.tres.

@export_group("Waves")
## Clearing this wave ends the beginner run.
@export var last_wave: int
## Waves 1 to this one take their units from wave_script and have no clock; the later ones are the
## real waves, called as in a real run.
@export var own_waves: int
@export var wave_script: WaveScript
@export var starting_gold: int
## Seconds between walking out through the gate and wave 1.
@export var first_wave_countdown: float
## Seconds between the emergency repair and wave 2.
@export var second_wave_countdown: float
## HP factor of the boss of last_wave.
@export var boss_hp_mult: float

@export_group("Wave 1")
## Share of max HP the commander starts the run with, the share no hit takes it under, and the most
## one hit takes.
@export var hero_start_hp: float
@export var hero_floor_hp: float
@export var hero_hit_cap: int
## Share of max HP the commander is put at before a potion lesson of the practice.
@export var drink_hp: float
## Seconds the commander walks around, from the first press of a movement key, before the tower lesson.
@export var move_time: float
## The fight freezes for the dodge this long before the first swing at the commander lands.
@export var freeze_before_hit: float
## The speed button is taught once some of the wave are dead and the nearest of the rest is further
## than speed_up_from metres; the way back to x1 once one is within speed_down_at.
@export var speed_up_from: float
@export var speed_down_at: float

@export_group("Skill cards")
## The card sets in order, one for each card step: the ids shown (RewardService.ANY_ACTIVE draws an
## active skill), the only one that can be taken (allow; none for any), how many rerolls it allows and
## whether its cards cost nothing (free).
@export var card_offers: Array[Dictionary] = []
## Seconds the fight stands still while the first card that can be paid rises out of the drawer.
@export var card_rise_time: float

@export_group("Early call")
## Seconds the button that calls the next wave is pointed at; the fight goes on meanwhile.
@export var call_hint_time: float
## Real seconds from the start of the break before wave 2, or from the end of the cards lesson that came
## in it, to the lesson about calling the wave early: two lessons never follow each other at once.
@export var call_after: float

@export_group("Battlecry")
## Real seconds the fight goes on after the Battlecry before the skill lesson stops it.
@export var cry_to_cast: float
## Real seconds a skill key pressed while the fight stood still is kept, to go off once it can.
@export var keep_skill: float

@export_group("Siege")
@export var siege_enemy: StringName
@export var siege_count: int
## How many of them turn on the commander that cuts them before they are taunted.
@export var siege_turn_count: int
## Share of max HP the Fortress is left with, after this many seconds.
@export var siege_hp_left: float
@export var siege_time: float

@export_group("Handed over")
## Real seconds a thing handed over stays in the middle of the screen before a press lets it go, then
## takes to fly to its place on the HUD, while the fight stands still.
@export var gift_hold: float
@export var gift_flight: float
## The Mithril comes once the Fortress is at this share of its max HP or under, the potion once the
## commander is under this share of its own.
@export var mithril_at: float
@export var potion_under: float
## Real seconds a HUD bar stays enlarged while its HP changes after a repair or a potion.
@export var bar_zoom_time: float

@export_group("Broken weapon")
## The card about the smithy comes once fewer enemies than this are left in the wave, and the Recall
## Scroll this many real seconds after it.
@export var card_foes: int
@export var card_to_scroll: float

@export_group("Weather")
## Real seconds from the first weather of an account to its lesson, and how long the fight stays still,
## counted from the first time the pointer goes over the weather's icon, to read what it does. A phone
## does not wait: the tap that opens the list ends the lesson.
@export var weather_wait: float
@export var weather_read: float

@export_group("Places")
## Metres behind the entry point, deeper in the quarter, the commander starts the walking lesson from.
@export var move_from: float
## Metres from the smithy the arrow that leads there goes.
@export var smithy_near: float
## Radius of the circle the commander must stand in for the emergency repair.
@export var repair_spot_radius: float
## Metres from the gate the commander may walk to while the scroll is taught.
@export var scroll_roam: float
## Metres past the gate the commander walks out to, along the trail on the ground, before the first
## swing is taught.
@export var leave_distance: float

@export_group("Full repair")
## Gold handed over for the shop's full repair in wave 2.
@export var full_repair_gold: int

@export_group("First fall")
## Seconds to pick the first revive buff, and the speed of the game meanwhile.
@export var first_pick_time: float
@export var first_pick_slow: float

@export_group("Boss weapon")
## Durability of the worn weapon the smithy practice hands over to mend. The beginner run's own boss
## weapon comes full.
@export var weapon_durability: int
## Seconds the new weapon stays in hand after each lesson about changing it, before the base sword
## comes back.
@export var swap_back_time: float
## Game seconds before wave 6 once the weapon is mended.
@export var free_time_after_repair: float

@export_group("Camera")
## Seconds the view takes to come back to the commander from the spawn point and from the siege, and
## rests on the tower before and after a card raises it.
@export var wave1_glide: float
@export var wave2_glide: float
@export var siege_glide: float
@export var tower_look: float
@export var tower_rest: float
