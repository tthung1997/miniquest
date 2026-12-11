## Run with Godot --headless --fixed-fps 60 --script res://tools/smoke_platformer.gd.
extends SceneTree

const RUN_SCENE: PackedScene = preload("res://scenes/quests/platformer_run.tscn")

var _failures: int = 0
var _last_landing: int = -1


func _initialize() -> void:
	await process_frame
	await _test_idle_crumble()
	await _test_climb_and_fall()
	await _test_milestone_cycling()
	await _test_countdown()
	quit(1 if _failures > 0 else 0)


func _test_idle_crumble() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	root.add_child(run)
	var hero: PlatformerHero = run.get_node("Hero")
	var ledges: Node2D = run.get_node("Ledges")
	var first: PlatformerLedge = ledges.get_child(0)
	var next: PlatformerLedge = ledges.get_child(1)
	var art: NinePatchRect = first.get_node("Art")
	await _frames(8)
	_expect(hero.is_on_floor(), "The hero should spawn on a ledge.")
	_set_key(KEY_SPACE, true)
	await _frames(15)
	_set_key(KEY_SPACE, false)
	_expect(hero.is_on_floor(), "Space should no longer jump.")
	paused = true
	await _frames(250)
	_expect(art.modulate == Color.WHITE, "Pause should stop the crumble countdown too.")
	paused = false
	await _frames(200)
	_expect(
		art.modulate != Color.WHITE and _is_solid(first),
		"The starting ledge should warn even if the hero never climbs.",
	)
	await _frames(25)
	_expect(
		not is_instance_valid(first) or not _is_solid(first),
		"The warning should end with the stationary hero's ledge losing collision.",
	)
	_expect(_is_solid(next), "Crumbling should not remove an unreached ledge.")
	var panel: RunEndPanel = run.get_node("%EndPanel")
	await _frames(40)
	_expect(panel.visible, "Waiting on the starting ledge should lead to a fatal fall.")
	run.queue_free()
	await process_frame


func _test_climb_and_fall() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.duration_seconds = 480 # The bot centers each landing before lining up the next jump.
	root.add_child(run)
	run.show_hero(HeroData.create("Climb smoke"))
	var hero: PlatformerHero = run.get_node("Hero")
	hero.ledge_landed.connect(_on_ledge_landed)
	var ledges: Node2D = run.get_node("Ledges")
	var score: Label = run.get_node("%Score")
	var milestone_plate: PanelContainer = run.get_node("%MilestonePlate")
	var milestone_label: Label = run.get_node("%MilestoneLabel")
	var high_index: int = 330
	var previous: PlatformerLedge = ledges.get_child(0)
	var opening: Vector3 = Vector3.ZERO
	var finale: Vector3 = Vector3.ZERO
	var precision_jumps: int = 0
	var pinpoint_landings: int = 0
	var first_pinpoint: int = high_index
	var seen_landmark_ids: Dictionary[StringName, bool] = {}
	await _frames(8)

	for target_index: int in range(1, high_index + 1):
		var target: PlatformerLedge = _find_ledge(ledges, target_index)
		if target == null:
			_expect(false, "Ledge %d was not generated in time." % target_index)
			break
		var milestone: PlatformerLandmark = target.landmark
		if target_index % PlatformerRun.MILESTONE_INTERVAL == 0:
			_expect(
				milestone != null and milestone.data != null and milestone.data.texture != null,
				"Milestone %d should carry a signature landmark with artwork." % target_index,
			)
			if milestone != null:
				_expect(
					not milestone.reached
					and milestone.get_parent() == target
					and target.surface_width >= milestone.data.platform_width,
					"Landmark %d should stand directly on its widened milestone platform."
					% target_index,
				)
				seen_landmark_ids[milestone.data.id] = true
		var shift: float = absf(target.position.x - previous.position.x)
		var gap: float = shift - (target.surface_width + previous.surface_width) * 0.5
		var dimensions := Vector3(target.surface_width, gap, previous.position.y - target.position.y)
		if target_index <= 40:
			opening += dimensions
		elif target_index > high_index - 40:
			finale += dimensions
			if target.surface_width <= 42.0 and gap >= 65.0:
				precision_jumps += 1
		if target.surface_width == 22.0:
			first_pinpoint = mini(first_pinpoint, target_index)
		if target.surface_width <= 24.0 and target_index > high_index - 40:
			pinpoint_landings += 1
		if target_index >= 120 and target_index % 7 == 0:
			_expect(target.surface_width >= 112.0 and shift <= 64.0, "Recovery ledge too tight.")
		var collision: CollisionShape2D = target.get_node("CollisionShape2D")
		var shape: RectangleShape2D = collision.shape
		var art: NinePatchRect = target.get_node("Art")
		_expect(
			shape.size.x == target.surface_width and art.size.x == shape.size.x + 4.0,
			"Each ledge's collision must match its walkable art.",
		)
		await _jump_to(hero, previous, target)
		if _last_landing != target_index:
			_expect(false, "The hero could not land on ledge %d." % target_index)
			break
		if milestone != null:
			_expect(
				milestone.reached and milestone_plate.visible
				and milestone_label.text.contains(str(target_index))
				and milestone_label.text.contains(milestone.data.display_name.to_upper()),
				"Landing on milestone %d should illuminate its landmark and HUD callout." % target_index,
			)
		previous = target

	if _last_landing == high_index:
		_expect(
			seen_landmark_ids.size() == 6,
			"Milestones 50 through 300 should each display a distinct signature structure.",
		)
		_expect(
			_find_ledge(ledges, 50) == null and _find_ledge(ledges, 300) == null,
			"Milestone platforms and their landmarks should free after scrolling off-screen.",
		)
		var change: Vector3 = (finale - opening) / 40.0
		_expect(
			change.x < -50.0 and change.y > 75.0 and change.z > 4.0,
			"Late ledges should have smaller landing areas and wider edge-to-edge gaps.",
		)
		_expect(precision_jumps >= 14, "The final stretch should combine narrow and wide-gap jumps.")
		_expect(
			pinpoint_landings >= 2 and pinpoint_landings <= 6,
			"The final stretch should include occasional 22-24 px landings.",
		)
		_expect(first_pinpoint < 295, "A 22 px ledge should appear before ledge 295.")

	_expect(score.text.ends_with(str(high_index)), "The HUD should show the highest actual landing.")
	await _expect_quick_crumbles(ledges, high_index)
	var panel: RunEndPanel = run.get_node("%EndPanel")
	for frame: int in range(540):
		if panel.visible:
			break
		await physics_frame
	var title: Label = panel.get_node("%Title")
	var details: Label = panel.get_node("%Details")
	_expect(panel.visible and title.text == "FELL INTO THE VOID", "A deep fall should end the run.")
	_expect(
		details.text.contains("Highest ledge    %d" % high_index),
		"The result should retain the highest ledge.",
	)
	run.queue_free()
	await process_frame


func _test_milestone_cycling() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	root.add_child(run)
	await process_frame
	run.call("_build_through", 550)
	var ledges: Node2D = run.get_node("Ledges")
	var unique_ids: Dictionary[StringName, bool] = {}
	for milestone: int in range(50, 501, 50):
		var ledge: PlatformerLedge = _find_ledge(ledges, milestone)
		_expect(
			ledge != null and ledge.landmark != null and ledge.landmark.data != null
			and ledge.landmark.data.texture != null,
			"Milestone %d should carry a landmark with artwork." % milestone,
		)
		if ledge != null and ledge.landmark != null and ledge.landmark.data != null:
			unique_ids[ledge.landmark.data.id] = true
	_expect(
		unique_ids.size() == 10,
		"Milestones 50 through 500 should each display a distinct signature structure.",
	)
	var cycled_ledge: PlatformerLedge = _find_ledge(ledges, 550)
	var first_ledge: PlatformerLedge = _find_ledge(ledges, 50)
	var cycled: PlatformerLandmark = cycled_ledge.landmark if cycled_ledge != null else null
	var first: PlatformerLandmark = first_ledge.landmark if first_ledge != null else null
	_expect(
		cycled != null and first != null and cycled.data == first.data,
		"Milestones beyond 500 should cycle cleanly through the signature landmarks.",
	)
	if cycled != null:
		var plaque: Label = cycled.get_node("%PlaqueLabel")
		_expect(
			plaque.text == "550",
			"Cycled milestone landmarks should display their exact milestone number.",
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


func _jump_to(hero: PlatformerHero, source: PlatformerLedge, target: PlatformerLedge) -> void:
	var target_x: float = target.position.x
	var index: int = target.height_index
	var direction: float = signf(target_x - hero.position.x)
	var action: StringName = &"move_right" if direction > 0.0 else &"move_left"
	var key: Key = KEY_W if index == 1 else (KEY_UP if index == 2 else KEY_NONE)
	Input.action_press(action)
	if absf(target_x - hero.position.x) > 90.0:
		# Long jumps need a takeoff near the ledge's edge, not from its center.
		var runup: float = maxf(0.0, source.surface_width * 0.5 - 12.0)
		var launch_x: float = source.position.x + direction * runup
		for step: int in range(26):
			if direction * (launch_x - hero.position.x) <= 1.0 or not hero.is_on_floor():
				break
			await physics_frame
		_expect(hero.is_on_floor(), "Ledge %d should allow a grounded takeoff." % index)
	if key != KEY_NONE:
		_set_key(key, true)
	else:
		Input.action_press(&"jump")
	for frame: int in range(45):
		await physics_frame
		if index == 1 and frame in [10, 28]:
			var doll: PaperDoll = hero.get_node("PaperDoll")
			var body: AnimatedSprite2D = doll.get_node("Silhouette/Body")
			var weapon: AnimatedSprite2D = doll.get_node("Weapon")
			_expect(not hero.is_on_floor(), "W should put the hero in the air.")
			_expect(is_zero_approx(doll.rotation), "The doll should not wobble in the air.")
			var clip: StringName = PaperDoll.WALK_CLIP if frame == 10 else PaperDoll.IDLE_CLIP
			_expect(
				body.animation == clip and not body.is_playing(),
				"The hero should hold a tucked rise pose, then a still fall brace.",
			)
			_expect(
				weapon.animation == body.animation and weapon.frame == body.frame,
				"The held weapon should follow the jump pose.",
			)
		if absf(hero.position.x - target_x) <= 6.0:
			Input.action_release(action)
		if _last_landing == index and absf(hero.position.x - target_x) <= 6.0:
			break
	Input.action_release(action)
	if key != KEY_NONE:
		_set_key(key, false)
	else:
		Input.action_release(&"jump")
	await physics_frame


func _expect_quick_crumbles(ledges: Node2D, reached: int) -> void:
	var previous_count: int = _solid_reached_ledges(ledges, reached)
	var first_frame: int = -1
	for frame: int in range(170):
		await physics_frame
		var count: int = _solid_reached_ledges(ledges, reached)
		if count < previous_count:
			if first_frame >= 0:
				_expect(
					absi(frame - first_frame - 69) <= 3,
					"High ledges should crumble about 1.15s apart.",
				)
				return
			first_frame = frame
			previous_count = count
	_expect(false, "At least two high ledges should crumble without any movement.")


func _solid_reached_ledges(ledges: Node2D, reached: int) -> int:
	var count: int = 0
	for ledge: PlatformerLedge in ledges.get_children():
		if ledge.height_index <= reached and _is_solid(ledge):
			count += 1
	return count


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


func _set_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
