extends SceneTree

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	await _test_quest_picker()
	quit(1 if _failures > 0 else 0)


func _test_quest_picker() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(main_scene) != OK:
		_expect(false, "Could not load the configured main scene.")
		return
	await process_frame

	_press_key(KEY_ENTER)
	await process_frame
	var slots: Node = current_scene.get_child(0)
	if slots is not CharacterSelect:
		_expect(false, "Could not open hero selection.")
		return
	var hero: HeroData = HeroData.create("Quest smoke")
	hero.gain_experience(Levelling.total_exp_for(2))
	slots.hero_chosen.emit(0, hero)
	await process_frame

	var hub: Node = current_scene.get_child(0)
	if hub is not Hub:
		_expect(false, "Could not open the hub.")
		return
	var start: Button = hub.get_node("%QuestButton")
	var picker: QuestPicker = hub.get_node("%QuestPicker")
	var arena: Button = picker.get_node("%ArenaButton")
	var platformer: Button = picker.get_node("%PlatformerButton")
	var back: Button = picker.get_node("%BackButton")
	var confirm: ConfirmDialog = hub.get_node("%ConfirmDialog")
	var stats: StatsPanel = hub.get_node("%StatsPanel")
	var stat_grid: GridContainer = stats.get_node("%StatGrid")
	var row: StatRow = stat_grid.get_child(0)
	row.increase_requested.emit(row.stat_name)
	_expect(stats.has_pending(), "Could not stage a stat point.")

	_press_key(KEY_ENTER)
	await process_frame
	_expect(picker.visible and not confirm.visible, "Start Quest should open the picker first.")
	_expect(root.gui_get_focus_owner() == arena, "Arena should have initial focus.")
	_press_key(KEY_TAB)
	_expect(root.gui_get_focus_owner() == platformer, "Tab should focus Platformer.")
	_press_key(KEY_TAB)
	_expect(root.gui_get_focus_owner() == back, "Tab should then focus Back.")
	_press_key(KEY_TAB)
	_expect(root.gui_get_focus_owner() == arena, "Tab should wrap within the picker.")

	_press_key(KEY_ESCAPE)
	_expect(not picker.visible and hub.is_inside_tree(), "Escape should return to the hub.")
	_expect(root.gui_get_focus_owner() == start, "Closing should restore focus to Start Quest.")
	_expect(stats.has_pending(), "Closing the picker should keep staged stat points.")

	_press_key(KEY_ENTER)
	await process_frame
	_click(back)
	_expect(not picker.visible and hub.is_inside_tree(), "Back should close the picker.")

	_press_key(KEY_ENTER)
	_click(platformer)
	_expect(not picker.visible and confirm.visible, "Choosing Platformer should prompt about points.")
	_press_key(KEY_ENTER) # The existing prompt focuses Discard, so this never saves.
	await process_frame
	var run: Node = current_scene.get_child(0)
	if run is not PlatformerRun:
		_expect(false, "Confirming should launch the Platformer run.")
		return
	_press_key(KEY_ESCAPE)
	var pause_menu: PauseMenu = run.get_node("%PauseMenu")
	_expect(paused and pause_menu.visible, "Escape should pause the platformer.")
	pause_menu.retreat_requested.emit()
	var end_panel: RunEndPanel = run.get_node("%EndPanel")
	_expect(end_panel.visible, "Retreat should show the results.")
	_click(end_panel.get_node("%ContinueButton"))
	await process_frame

	var returned: Node = current_scene.get_child(0)
	if returned is not Hub:
		_expect(false, "Continue should return from Platformer to the hub.")
		return
	_expect(not paused, "The hub should not inherit the run's pause.")
	_click(returned.get_node("%QuestButton"))
	var returned_picker: QuestPicker = returned.get_node("%QuestPicker")
	await process_frame
	_expect(returned_picker.visible, "Start Quest should reopen after the platformer.")
	_click(returned_picker.get_node("%ArenaButton"))
	await process_frame
	_expect(current_scene.get_child(0) is ArenaRun, "Choosing Arena should still launch it.")


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.keycode = code
	event.physical_keycode = code
	_send_press(event)


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.device = InputEvent.DEVICE_ID_MOUSE
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	_send_press(event)


func _send_press(event: InputEvent) -> void:
	event.set_pressed(true)
	root.push_input(event, true)
	event.set_pressed(false)
	root.push_input(event, true)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
