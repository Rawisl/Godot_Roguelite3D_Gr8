class_name SlotActions
extends RefCounted
## Why the Build panel greys out a tower right now, shared with the HUD. BuildService still checks
## every placement again when it runs; this only decides what the UI greys out and why.

## Why placements are refused right now, &"" when they may go ahead: the UI reasons first
## (pause menu, Hazard Trial), then the service's own rule (it also refuses during the boss intro).
static func transaction_block(service: BuildService) -> StringName:
	if TimeManager.is_paused:
		return &"PAUSED"
	if GameState.wave_state == &"HAZARD_TRIAL":
		return &"HAZARD"
	if service == null:
		return &""
	match service.get_operate_block_reason():
		BuildService.PAUSED:
			return &"PAUSED"
		BuildService.IN_HAZARD:
			return &"HAZARD"
		BuildService.NO_MANAGE:
			return &"NO_MANAGE"
	return &""


static func blocked_text(reason: StringName) -> String:
	match reason:
		&"PAUSED":
			return TranslationServer.translate(&"panel.paused_read_only")
		&"HAZARD", &"IN_HAZARD":
			return TranslationServer.translate(&"panel.in_hazard")
		&"NO_MANAGE":
			return TranslationServer.translate(&"panel.no_manage")
	return ""


## Why a tower cannot be placed, for each reason of BuildService.get_build_options() and the
## transaction blocks. Unknown reasons give no text.
static func build_reason_text(reason: StringName) -> String:
	match reason:
		BuildService.WINDOW_CLOSED:
			return TranslationServer.translate(&"panel.build.window_closed")
		BuildService.NO_PLACEMENTS:
			return TranslationServer.translate(&"panel.build.no_placements")
	return blocked_text(reason)
