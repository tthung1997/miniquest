## Run with Godot --headless --fixed-fps 60 --script res://tools/smoke_platformer.gd.
extends SceneTree

const RUN_SCENE: PackedScene = preload("res://scenes/quests/platformer_run.tscn")

var _failures: int = 0
var _last_landing: int = -1


func _initialize() -> void:
	await process_frame
	await _test_climb_and_fall()
	await _test_countdown()
	quit(1 if _failures > 0 else 0)


func _test_climb_and_fall() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	root.add_child(run)
	run.show_hero(HeroData.create("Climb smoke"))
	var hero: PlatformerHero = run.get_node("Hero")
	hero.ledge_landed.connect(_on_ledge_landed)
	var ledges: Node2D = run.get_node("Ledges")
	var first: PlatformerLedge = ledges.get_child(0)
	var score: Label = run.get_node("%Score")
	var high_index: int = run.warning_ramp_ledges + 3
	await _frames(8)
	_expect(hero.is_on_floor(), "The hero should spawn on a ledge.")

	for target_index: int in range(1, high_index + 1):
		var target: PlatformerLedge = _find_ledge(ledges, target_index)
		if target == null:
			_expect(false, "Ledge %d was not generated in time." % target_index)
			break
		var retiring: PlatformerLedge = _find_ledge(ledges, target_index - 3)
		await _jump_to(hero, target.position.x, target_index)
		if _last_landing != target_index:
			_expect(false, "The hero could not land on ledge %d." % target_index)
			break
		if target_index == 3:
			await _frames(24)
			_expect(
				is_instance_valid(first) and _is_solid(first),
				"The first retired ledge should still be warning at 0.4s.",
			)
		if target_index == high_index:
			await _frames(24)
			_expect(
				not is_instance_valid(retiring) or not _is_solid(retiring),
				"At the top of the ramp the retired ledge should be gone sooner.",
			)
			_expect(not is_instance_valid(first), "The faded first ledge should have been freed.")

	_expect(score.text.ends_with(str(high_index)), "The HUD should show the highest actual landing.")
	Input.action_press(&"move_right")
	await _frames(120)
	Input.action_release(&"move_right")
	var panel: RunEndPanel = run.get_node("%EndPanel")
	var title: Label = panel.get_node("%Title")
	var details: Label = panel.get_node("%Details")
	_expect(panel.visible and title.text == "FELL INTO THE VOID", "A deep fall should end the run.")
	_expect(
		details.text.contains("Highest ledge    %d" % high_index),
		"The result should retain the highest ledge.",
	)
	run.queue_free()
	await process_frame


func _test_countdown() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.duration_seconds = 1
	root.add_child(run)
	var time: Label = run.get_node("%Time")
	var panel: RunEndPanel = run.get_node("%EndPanel")
	var title: Label = panel.get_node("%Title")
	_expect(time.text == "0:01", "The countdown should start at its configured duration.")
	paused = true
	await _frames(70)
	_expect(not panel.visible and time.text == "0:01", "Pause should stop the countdown.")
	paused = false
	await _frames(70)
	_expect(panel.visible and title.text == "TIME UP", "Time running out should end the run.")
	_expect(time.text == "0:00", "The time-up result should leave zero on the clock.")
	run.queue_free()
	await process_frame


func _jump_to(hero: PlatformerHero, target_x: float, index: int) -> void:
	var action: StringName = &"move_right" if target_x > hero.position.x else &"move_left"
	Input.action_press(action)
	Input.action_press(&"jump")
	for frame: int in range(45):
		await physics_frame
		if index == 1 and frame == 10:
			var doll: PaperDoll = hero.get_node("PaperDoll")
			var body: AnimatedSprite2D = doll.get_node("Silhouette/Body")
			var weapon: AnimatedSprite2D = doll.get_node("Weapon")
			_expect(doll.scale.y > 1.0, "A full jump should show the stretched rise pose.")
			_expect(
				weapon.animation == body.animation and weapon.frame == body.frame,
				"The held weapon should follow the jump pose.",
			)
		if absf(hero.position.x - target_x) <= 6.0:
			Input.action_release(action)
		if _last_landing == index:
			break
	Input.action_release(action)
	Input.action_release(&"jump")
	await physics_frame


func _on_ledge_landed(ledge: PlatformerLedge) -> void:
	_last_landing = ledge.height_index


func _find_ledge(ledges: Node2D, index: int) -> PlatformerLedge:
	for ledge: PlatformerLedge in ledges.get_children():
		if ledge.height_index == index:
			return ledge
	return null


func _is_solid(ledge: PlatformerLedge) -> bool:
	var shape: CollisionShape2D = ledge.get_node("CollisionShape2D")
	return not shape.disabled


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
