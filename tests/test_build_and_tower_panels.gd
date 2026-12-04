extends Control
## Checks the Build, Tower and Heal station panels against a fake BuildService. Press F6: the checks
## run first and print a summary, then click the window once and use the keys:
## 1: Build panel with the normal entries. 2: the path-blocked entry (red ring on hover).
## 3: the ground-full and heal-limit entries. 4: Tower panel at level 13 with the tier 2 gate closed.
## 5: Tower panel at level 13 with the gate open. 6: starter tower that cannot be sold yet.
## 7: Heal station at level 5. 8: Heal station at MAX. 9: hover the first entry (ghost and ring show).
## 0: move off it (both go away). R: a ruined slot, with "Dọn đổ nát" at the end of the menu.

const ARROW := preload("res://data/towers/arrow.tres")
const HEAL := preload("res://data/towers/heal_station.tres")
const BARRICADE := preload("res://data/towers/barricade.tres")
const CANNON := preload("res://data/towers/cannon.tres")
const GHOST_POS := Vector3(4, 0, -2)

var _passed := 0
var _failed := 0

@onready var _fake: FakeBuildService = $FakeService
@onready var _build: BuildPanel = $BuildPanel
@onready var _tower: TowerPanel = $TowerPanel
@onready var _heal: HealStationPanel = $HealPanel
@onready var _ring: RangeRing = %Ring

func _ready() -> void:
	# Stands in for PanelHost: the build preview draws the ring and the ghost of the tower type.
	_fake.tower_scenes[&"arrow"] = preload("res://entities/tower/arrow.tscn")
	_fake.tower_scenes[&"barricade"] = preload("res://entities/tower/barricade.tscn")
	_build.preview_requested.connect(_on_preview)
	_build.preview_cleared.connect(_ring.hide_ring)
	%Camera.look_at(GHOST_POS)
	await get_tree().process_frame
	await _run_checks()
	print("test_build_and_tower_panels: %d passed, %d failed" % [_passed, _failed])
	_show_build(_normal_options())

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_show_build(_normal_options())
		KEY_2:
			_show_build([_option(&"BLOCKS_PATH", 0, 0)])
		KEY_3:
			_show_build([_option(&"GROUND_FULL", 0, 0), _option(&"HEAL_LIMIT", 0, 0, HEAL)])
		KEY_4:
			_show_tower(13, true, false)
		KEY_5:
			_show_tower(13, false, false)
		KEY_6:
			_show_tower(3, false, false, 3)
		KEY_7:
			_show_heal(5, false)
		KEY_8:
			_show_heal(36, true)
		KEY_9:
			_buttons(_build)[0].mouse_entered.emit()
		KEY_0:
			_buttons(_build)[0].mouse_exited.emit()
		KEY_R:
			_show_ruined()

func _on_preview(_slot_id: StringName, type: StringName, radius: float, blocked: bool, min_radius: float) -> void:
	_ring.show_at(GHOST_POS, radius, blocked, _fake.tower_scenes.get(type) as PackedScene, min_radius)

func _run_checks() -> void:
	await _check_build_entries()
	await _check_blocked_preview()
	await _check_ghost_without_range()
	await _check_dead_zone()
	await _check_clear_rubble()
	_check_hover_after_target_destroyed()
	_check_tower_locked_upgrade()
	_check_tower_tier_and_sell_lock()
	await _check_heal_upgrade()
	_check_reclaim()
	_check_blocked_tower()
	await _check_reclaim_dialog()
	_check_wheel_pages()
	_check_wheel_main_reasons()
	_check_wheel_build_reasons()
	_check_wheel_cell_colours()

func _check_hover_after_target_destroyed() -> void:
	var highlight := HoverHighlight.new()
	var enemy := Enemy.new()
	enemy.data = EnemyData.new()
	enemy.health = HealthComponent.new()
	enemy.add_child(enemy.health)
	var tower := Tower.new()
	enemy.current_target = tower
	highlight._tooltip = Panel.new()
	highlight._name_label = Label.new()
	highlight._health_label = Label.new()
	highlight._health_bar = ProgressBar.new()
	for control in [highlight._name_label, highlight._health_label, highlight._health_bar]:
		highlight._tooltip.add_child(control)
	highlight._tooltip_text = Label.new()
	highlight._tooltip.add_child(highlight._tooltip_text)
	add_child(highlight._tooltip)
	highlight._tooltip.hide()
	highlight._tooltip_target = enemy
	tower.free()
	highlight._process(0.0)
	var target_line := UiFormat.tr_fmt(&"hover.enemy.target", {"target": tr(&"hover.target.none")})
	_expect(highlight._tooltip.visible and highlight._tooltip_text.text.ends_with(target_line),
		"hover shows no target after the targeted tower was freed")
	highlight._tooltip.free()
	enemy.free()
	highlight.free()

## Build panel: a locked entry is greyed and says why, a free one stays live.
const GHOST_BLOCKED := Color("#FF2D2D", 0.45)
const GHOST_FREE := Color(1, 1, 1, 0.4)

func _check_build_entries() -> void:
	await _show_build(_normal_options())
	var buttons := _buttons(_build)
	_expect(buttons.size() == 2, "build: two entries shown")
	_expect(not buttons[0].disabled and _texts(buttons[0]) == PackedStringArray([tr(ARROW.display_name), "50"]), "build: free entry is live, no reason line")

	await _show_build([_option(&"GROUND_FULL", 0, 0)])
	var full := _buttons(_build)[0]
	_expect(full.disabled, "build: ground full greys the entry")
	_expect(full.tooltip_text == UiFormat.tr_fmt(&"panel.build.ground_full", {"max": GameConfig.max_ground_buildings}),
		"build: ground full reason shows the cap")

	await _show_build([_option(&"HEAL_LIMIT", 0, 0, HEAL)])
	var limit := _buttons(_build)[0]
	_expect(limit.disabled and limit.tooltip_text == UiFormat.tr_fmt(&"panel.build.heal_limit", {"max": GameConfig.heal_tower_max_count}),
		"build: heal limit greys the entry with its reason")

	await _show_build([_option(&"", 5, 0)])
	var short := _buttons(_build)[0]
	_expect(short.disabled and short.tooltip_text == UiFormat.tr_fmt(&"panel.need_gold", {"gold": 5}),
		"build: missing gold still shows the gold line")

## A blocked-path entry shows its reason and sends the red preview when hovered.
func _check_blocked_preview() -> void:
	await _show_build([_option(&"BLOCKS_PATH", 0, 0)])
	var blocked := _buttons(_build)[0]
	_expect(blocked.disabled and blocked.tooltip_text == tr(&"panel.build.blocks_path"), "build: blocked path greys the entry")
	var got: Array = []
	_build.preview_requested.connect(func(_id, _type, _radius, flag, _min): got.append(flag), CONNECT_ONE_SHOT)
	blocked.mouse_entered.emit()
	_expect(got == [true], "build: blocked entry asks for the red preview")
	_expect(blocked.tooltip_text == tr(&"panel.build.blocks_path"), "build: blocked entry tooltip says why")
	_expect(_ring.visible and _ghost_color() == GHOST_BLOCKED, "preview: blocked build shows a red ghost on the ring")
	blocked.mouse_exited.emit()
	_expect(not _ring.visible and _ring._ghost == null, "preview: leaving the entry removes ring and ghost")
	await _show_build(_normal_options())
	_buttons(_build)[0].mouse_entered.emit()
	_expect(_ring.visible and _ghost_color() == GHOST_FREE, "preview: allowed build shows a white ghost")
	_buttons(_build)[0].mouse_exited.emit()

## Barricade has no attack range: the ring stays hidden, the ghost still shows and turns red when blocked.
func _check_ghost_without_range() -> void:
	await _show_build([_option(&"BLOCKS_PATH", 0, 0, BARRICADE)])
	var b := _buttons(_build)[0]
	b.mouse_entered.emit()
	_expect(not _ring.visible and _ghost_color() == GHOST_BLOCKED, "preview: a tower with no range still shows its red ghost")
	b.mouse_exited.emit()
	_expect(_ring._ghost == null, "preview: leaving removes the ghost of a tower with no range")

## Cannon cannot hit inside its min_range: the preview draws a disc and rim there; Arrow draws none.
func _check_dead_zone() -> void:
	_fake.tower_scenes[&"cannon"] = preload("res://entities/tower/cannon.tscn")
	await _show_build([_option(&"", 0, 0, CANNON)])
	_buttons(_build)[0].mouse_entered.emit()
	_expect(_ring._dead_disc.visible and _ring._dead_edge.visible, "preview: cannon shows its dead zone")
	_expect(is_equal_approx((_ring._dead_disc.mesh as CylinderMesh).top_radius, CANNON.min_range), "preview: the dead zone has the radius min_range")
	_ring.hide_ring()
	_expect(not _ring._dead_disc.visible and not _ring._dead_edge.visible, "preview: hiding the ring hides the dead zone")
	await _show_build(_normal_options())
	_buttons(_build)[0].mouse_entered.emit()
	_expect(_ring.visible and not _ring._dead_disc.visible, "preview: a tower with min_range 0 draws no dead zone")
	_ring.show_at(GHOST_POS, 3.0, false, null, 4.0)
	_expect(not _ring._dead_disc.visible, "preview: a dead zone as wide as the range is not drawn")
	_ring.hide_ring()

## A ruined slot offers "Dọn đổ nát" at the end; pressing it clears the slot and the button goes away.
func _check_clear_rubble() -> void:
	await _show_build(_normal_options())
	_expect(not _build._clear.visible, "rubble: no clear button on an empty slot")
	await _show_ruined()
	_expect(_build._clear.visible and _texts(_build._clear).has(tr(&"panel.build.clear_rubble")), "rubble: ruined slot shows the clear button")
	_build._clear.pressed.emit()
	await get_tree().process_frame
	_expect(_fake.cleared == 1 and not _build._clear.visible, "rubble: pressing clears the slot once and hides the button")
	await get_tree().create_timer(BuildPanel.BUTTON_LOCK_TIME + 0.05).timeout

## Tower panel: upgrade to tier 2 is grey until the Commander reaches the gate level.
func _check_tower_locked_upgrade() -> void:
	_show_tower(13, true, false)
	var need := UiFormat.tr_fmt(&"panel.need_commander_level", {"level": GameConfig.tower_gate_tier2})
	_expect(_tower._upgrade.disabled and _tower._upgrade.tooltip_text.begins_with(need), "tower: locked upgrade is grey with the level")
	_expect(_texts(_tower._upgrade).has(need), "tower: locked upgrade names the Commander level")
	_show_tower(13, false, false)
	_expect(not _tower._upgrade.disabled, "tower: open gate allows the upgrade")
	_tower._upgrade.pressed.emit()
	_expect(_fake.upgrades == 1 and not get_tree().paused and not ScreenManager.has_dialog(), "tower: upgrading is immediate")

## Tower panel shows the model tier with the level, and a starter tower that cannot be sold yet is grey.
func _check_tower_tier_and_sell_lock() -> void:
	_show_tower(13, false, false)
	_expect(_tower._level.text == UiFormat.tr_fmt(&"panel.tower.level_tier", {"level": 13, "tier": 2}),
		"tower: level 13 shows tier 2")
	_show_tower(3, false, false, 3)
	_expect(_tower._sell.disabled and _tower._sell.visible, "tower: starter tower cannot be sold yet")
	_expect(_texts(_tower._sell).has(UiFormat.tr_fmt(&"panel.tower.sell_locked", {"wave": 3})), "tower: sell lock names the wave")
	_show_tower(3, false, false, 0)
	_expect(not _tower._sell.disabled, "tower: sell opens once the lock is gone")

## Heal station: upgrade is live in PREP, grey at MAX and hidden in combat.
func _check_heal_upgrade() -> void:
	_show_heal(5, false)
	_expect(not _heal._upgrade.disabled and _heal._upgrade.visible, "heal: upgrade live in PREP")
	_heal._upgrade.pressed.emit()
	_expect(_fake.upgrades == 2 and not get_tree().paused and not ScreenManager.has_dialog(), "heal: upgrading is immediate")
	_expect(_heal._upgrade.tooltip_text == tr(&"panel.heal.upgrade_tip"), "heal: upgrade tooltip says only the gained store is added")
	await get_tree().process_frame
	var one_line := _heal._upgrade.custom_minimum_size.y
	_show_heal(5, false, true, true)
	await get_tree().process_frame
	_expect(is_equal_approx(_heal._upgrade.custom_minimum_size.y, one_line), "heal: the missing gold line does not change the button height")
	_show_tower(5, false, false)
	await get_tree().process_frame
	var tower_one := _tower._upgrade.custom_minimum_size.y
	_show_tower(5, false, true)
	await get_tree().process_frame
	_expect(is_equal_approx(_tower._upgrade.custom_minimum_size.y, tower_one), "tower: the missing gold line does not change the button height")
	_expect(_heal._level_row._value.text == UiFormat.tr_fmt(&"panel.heal.level_value",
		{"level": 5, "max": GameConfig.tower_max_level, "tier": 1}), "heal: level row shows level, max and tier")
	_show_heal(36, true)
	_expect(_heal._upgrade.disabled and _texts(_heal._upgrade).has(tr(&"panel.max")), "heal: MAX is grey")
	_show_heal(5, false, false)
	_expect(_heal._upgrade.visible and _heal._upgrade.disabled, "heal: upgrade greyed outside PREP")

## Reclaim sits next to Sell while the window is open, greys once the tower was used and hides
## when the window closed, on the Tower and the Heal station panel alike.
func _check_reclaim() -> void:
	var window := GameConfig.reclaim_window
	for panel: Control in [_tower, _heal]:
		var name := "tower" if panel == _tower else "heal"
		var box := panel._reclaim_box as Control
		var button := box.get_node(^"Reclaim") as PanelButton
		_show_reclaim(panel, true, window * 0.5)
		_expect(box.visible and not button.disabled, name + ": reclaim shows while the window is open")
		_expect(_texts(button).has(UiFormat.tr_fmt(&"panel.tower.reclaim", {"gold": 45})), name + ": reclaim names the full refund")
		_expect(is_equal_approx((box.get_node(^"Window") as ProgressBar).value, 0.5), name + ": the bar shows the window left")
		_show_reclaim(panel, false, window * 0.5)
		_expect(box.visible and button.disabled, name + ": a used tower greys reclaim")
		_show_reclaim(panel, false, 0.0)
		_expect(not box.visible, name + ": reclaim hides once the window closed")
	_fake.tower_info = {}

## Paused or in the Hazard Trial the Tower panel stays readable with every action greyed.
func _check_blocked_tower() -> void:
	_fake.prep = false
	_show_tower(5, false, false)
	_expect(_tower._upgrade.disabled and _tower._sell.disabled, "tower: actions grey while building is refused")
	_expect(_tower._sell.tooltip_text == tr(&"panel.paused_read_only"), "tower: the tooltip says why")
	_fake.prep = true
	_show_tower(5, false, false)
	_expect(not _tower._upgrade.disabled and not _tower._sell.disabled, "tower: actions come back")

## Reclaim asks with its own text, not the Sell one.
func _check_reclaim_dialog() -> void:
	_show_reclaim(_tower, true, GameConfig.reclaim_window)
	var sell := SlotActions.confirm_sale(_fake, &"W1", false)
	_expect(sell != null and sell._body_key == &"dialog.sell.body", "sell: the dialog uses the sell text")
	ScreenManager.close_all_dialogs()
	await get_tree().process_frame
	var reclaim := SlotActions.confirm_sale(_fake, &"W1", true)
	_expect(reclaim != null and reclaim._body_key == &"dialog.reclaim.body", "reclaim: the dialog uses its own text")
	_expect(reclaim != null and reclaim._body.text.contains("45"), "reclaim: the text names the refund")
	ScreenManager.close_all_dialogs()
	await get_tree().process_frame
	_fake.tower_info = {}

## A ruined slot offers the rebuild and four new towers: the wheel pages through all five.
func _check_wheel_pages() -> void:
	var wheel := SlotWheel.new()
	add_child(wheel)
	var rebuild := _option(&"", 0, 0, CANNON, 3)
	rebuild.rebuild = true
	_fake.build_options = [_option(&"", 0, 0), _option(&"", 0, 0, CANNON), _option(&"", 0, 0, HEAL),
		_option(&"", 0, 0, BARRICADE), rebuild]
	wheel.open(&"W1")
	wheel.show_page(SlotWheel.Page.BUILD)
	var seen: Array[Dictionary] = []
	for turn in 2:
		_expect(wheel.cells.size() == 4, "wheel: page %d keeps four cells" % (turn + 1))
		_expect(wheel.cells[3].get("next_page", false) and wheel.cells[3].note == "%d/2" % (turn + 1), "wheel: the last cell turns to page %d" % (turn + 1))
		for i in 3:
			if wheel.cells[i].has("option"):
				seen.append(wheel.cells[i].option)
		wheel.press(3)
	_expect(seen.size() == 5 and seen[0] == rebuild, "wheel: all five options show, rebuild first")
	_expect(wheel.page == SlotWheel.Page.BUILD and wheel.cells[0].get("option") == rebuild, "wheel: the last page turns back to the first")
	_fake.build_options = _normal_options()
	wheel.show_page(SlotWheel.Page.BUILD)
	_expect(wheel.cells.size() == 4 and not wheel.cells[3].has("next_page") and wheel.cells[3].locked, "wheel: four or fewer options need no page turn")
	wheel.close()
	wheel.free()

## Every locked cell of the main page names its reason; open cells carry none.
func _check_wheel_main_reasons() -> void:
	var wheel := SlotWheel.new()
	add_child(wheel)
	var cell := SlotWheel.Cell
	_fake.sell_locked_until = 0

	_fake.tower_info = {}
	wheel.open(&"W1")
	_expect(wheel.cells[cell.BUILD].reason == "", "reason: open build cell has none")
	for index in [cell.UPGRADE, cell.SELL, cell.RECLAIM]:
		_expect(wheel.cells[index].reason == tr(&"wheel.lock.empty"), "reason: empty slot, cell %d" % index)

	if _fake.ruined_slot == null:
		_fake.ruined_slot = Slot.new()
	_fake.ruined_slot.state = Enums.SlotState.RUINED
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.UPGRADE].reason == tr(&"wheel.lock.ruined"), "reason: ruined upgrade")
	_expect(wheel.cells[cell.RECLAIM].reason == tr(&"wheel.lock.ruined"), "reason: ruined reclaim")
	_expect(not wheel.cells[cell.SELL].locked and wheel.cells[cell.SELL].reason == "", "reason: clearing rubble is open")
	_fake.ruined_slot.state = Enums.SlotState.EMPTY

	_set_wheel_info({"can_reclaim": true, "reclaim_time_left": GameConfig.reclaim_window})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.BUILD].reason == tr(&"wheel.lock.occupied"), "reason: occupied build")
	for index in [cell.UPGRADE, cell.SELL, cell.RECLAIM]:
		_expect(not wheel.cells[index].locked and wheel.cells[index].reason == "", "reason: open cell %d has none" % index)

	_set_wheel_info({"is_max": true})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.UPGRADE].reason == tr(&"panel.max"), "reason: max level")
	_set_wheel_info({"upgrade_locked": true, "upgrade_required_level": 7, "upgrade_shortfall": 5})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.UPGRADE].reason == UiFormat.tr_fmt(&"panel.need_commander_level", {"level": 7}), "reason: commander level")
	_set_wheel_info({"upgrade_shortfall": 5})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.UPGRADE].reason == UiFormat.tr_fmt(&"panel.need_gold", {"gold": 5}), "reason: upgrade gold")

	_set_wheel_info({})
	_fake.sell_locked_until = 3
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.SELL].reason == UiFormat.tr_fmt(&"panel.tower.sell_locked", {"wave": 3}), "reason: starter sale wave")
	_fake.sell_locked_until = 0

	_set_wheel_info({"is_starter": true})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.RECLAIM].reason == tr(&"wheel.lock.reclaim_starter"), "reason: starter reclaim")
	_set_wheel_info({"has_been_used": true})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.RECLAIM].reason == tr(&"wheel.lock.reclaim_used"), "reason: used tower")
	_set_wheel_info({})
	wheel.show_page(SlotWheel.Page.MAIN)
	_expect(wheel.cells[cell.RECLAIM].reason == tr(&"wheel.lock.reclaim_expired"), "reason: window closed")

	_fake.prep = false
	wheel.show_page(SlotWheel.Page.MAIN)
	for index in 4:
		_expect(wheel.cells[index].locked and wheel.cells[index].reason == tr(&"panel.paused_read_only"),
			"reason: paused outranks the rest, cell %d" % index)
	_fake.prep = true
	_fake.tower_info = {}
	wheel.close()
	wheel.free()

func _check_wheel_build_reasons() -> void:
	var wheel := SlotWheel.new()
	add_child(wheel)
	var expected := {
		&"GROUND_FULL": UiFormat.tr_fmt(&"panel.build.ground_full", {"max": GameConfig.max_ground_buildings}),
		&"HEAL_LIMIT": UiFormat.tr_fmt(&"panel.build.heal_limit", {"max": GameConfig.heal_tower_max_count}),
		&"BLOCKS_PATH": tr(&"panel.build.blocks_path"),
		&"TUTORIAL": tr(&"panel.build.tutorial"),
		&"ENEMY_IN_CELL": tr(&"panel.build.enemy_in_cell"),
	}
	wheel.open(&"W1")
	for reason: StringName in expected:
		_fake.build_options = [_option(reason, 0, 0)]
		wheel.show_page(SlotWheel.Page.BUILD)
		_expect(wheel.cells[0].reason == expected[reason], "reason: build %s" % reason)
		_expect(wheel.cells[1].locked and wheel.cells[1].reason == "", "reason: filler cell stays silent")
	_fake.build_options = [_option(&"", 5, 0), _option(&"", 0, 0, CANNON)]
	wheel.show_page(SlotWheel.Page.BUILD)
	_expect(wheel.cells[0].reason == UiFormat.tr_fmt(&"panel.need_gold", {"gold": 5}), "reason: build gold")
	_expect(wheel.cells[1].reason == "", "reason: affordable tower has none")
	_fake.prep = false
	wheel.show_page(SlotWheel.Page.BUILD)
	_expect(wheel.cells[0].reason == tr(&"panel.paused_read_only"), "reason: build page paused")
	_fake.prep = true
	_fake.build_options = _normal_options()
	wheel.close()
	wheel.free()

## With a tower on the slot Build is locked and Sell is open.
func _check_wheel_cell_colours() -> void:
	var wheel := SlotWheel.new()
	add_child(wheel)
	_set_wheel_info({})
	wheel.open(&"W1")
	var locked := SlotWheel.Cell.BUILD
	var open := SlotWheel.Cell.SELL
	_expect(wheel.cell_colour(locked) == wheel.cell_locked, "colour: locked cell")
	_expect(wheel.cell_colour(open) == wheel.cell_fill, "colour: open cell")
	wheel.hovered = locked
	_expect(wheel.cell_colour(locked) == wheel.cell_locked_hover, "colour: hovered locked cell")
	wheel.hovered = open
	_expect(wheel.cell_colour(open) == wheel.cell_hover, "colour: hovered open cell")
	_fake.tower_info = {}
	wheel.close()
	wheel.free()

## An Arrow tower on the slot with an affordable upgrade and a closed reclaim window; the
## overrides change one thing.
func _set_wheel_info(overrides: Dictionary) -> void:
	_fake.tower_info = {
		"data": ARROW, "level": 1, "sell_value": 20, "is_max": false, "upgrade_cost": 50,
		"upgrade_shortfall": 0, "upgrade_required_level": 0, "upgrade_locked": false,
		"can_reclaim": false, "reclaim_value": 45, "reclaim_time_left": 0.0,
		"is_starter": false, "has_been_used": false,
	}
	_fake.tower_info.merge(overrides, true)

func _show_reclaim(panel: Control, can_reclaim: bool, time_left: float) -> void:
	var data: TowerData = ARROW if panel == _tower else HEAL
	_fake.sell_locked_until = 0
	_fake.tower_info = {
		"data": data, "level": 1, "hp": 100, "max_hp": 100, "range": 8.0,
		"priority": Enums.TargetPriority.FIRST, "can_target": true, "is_max": false,
		"sell_value": 40, "upgrade_cost": 50, "upgrade_shortfall": 0,
		"upgrade_required_level": 0, "upgrade_locked": false,
		"can_reclaim": can_reclaim, "reclaim_value": 45, "reclaim_time_left": time_left,
	}
	panel.open(&"W1")

## refresh() frees the old entries with queue_free, so the checks wait one frame before reading them.
func _show_build(options: Array[Dictionary]) -> void:
	_fake.build_options = options
	_build.open(&"W1")
	await get_tree().process_frame

func _show_tower(level: int, locked: bool, short: bool, sell_wave := 0) -> void:
	_fake.sell_locked_until = sell_wave
	_fake.tower_info = {
		"data": ARROW, "level": level, "hp": 100, "max_hp": 100, "range": 8.0,
		"priority": Enums.TargetPriority.FIRST, "can_target": true, "is_max": false,
		"sell_value": 20, "upgrade_cost": 50, "upgrade_shortfall": 5 if short else 0,
		"upgrade_required_level": GameConfig.tower_gate_tier2 if locked else 0, "upgrade_locked": locked,
	}
	_tower.open(&"W1")

func _show_heal(level: int, is_max: bool, in_prep := true, short := false) -> void:
	var info := {"data": HEAL, "level": level, "hp": 150, "max_hp": 300, "sell_value": 30, "is_max": is_max,
		"upgrade_cost": 40, "upgrade_shortfall": 5 if short else 0, "upgrade_locked": false, "upgrade_required_level": 0}
	_heal.show_info(info, in_prep)

## A destroyed Arrow tower left its rubble on the slot.
func _show_ruined() -> void:
	if _fake.ruined_slot == null:
		_fake.ruined_slot = Slot.new()
	_fake.ruined_slot.state = Enums.SlotState.RUINED
	var rebuild := _option(&"", 0, 0)
	rebuild.rebuild = true
	await _show_build([rebuild])

func _exit_tree() -> void:
	if _fake.ruined_slot != null:
		_fake.ruined_slot.free()

func _normal_options() -> Array[Dictionary]:
	return [_option(&"", 0, 0), _option(&"", 0, 0, HEAL, 1)]

## One fake entry of BuildService.get_build_options(). The fields match the real function.
func _option(reason: StringName, shortfall: int, gold: int, data: TowerData = ARROW, level := 1) -> Dictionary:
	return {"data": data, "level": level, "cost": 50 + gold, "shortfall": shortfall, "rebuild": false, "locked_reason": reason}

func _buttons(panel: Node) -> Array[Button]:
	var found: Array[Button] = []
	found.assign(panel.get_node("%Options").get_children())
	return found

## Every Label text under a button, so the checks read what the player reads.
func _texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child in node.find_children("*", "Label", true, false):
		var label := child as Label
		if label.text != "":
			out.append(label.text)
	return out

## Colour of the ghost's mesh, or Color(0, 0, 0, 0) when there is no ghost.
func _ghost_color() -> Color:
	if not is_instance_valid(_ring._ghost):
		return Color(0, 0, 0, 0)
	var mesh := _ring._ghost.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	return (mesh.material_override as StandardMaterial3D).albedo_color

func _expect(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("test_build_and_tower_panels FAILED: " + what)
