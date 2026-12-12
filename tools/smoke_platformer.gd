## Run with Godot --headless --fixed-fps 60 --script res://tools/smoke_platformer.gd.
extends SceneTree

const RUN_SCENE: PackedScene = preload("res://scenes/quests/platformer_run.tscn")
const HERO_SCENE: PackedScene = preload("res://scenes/quests/platformer_hero.tscn")
const LEDGE_SCENE: PackedScene = preload("res://scenes/quests/platformer_ledge.tscn")
const KIND = PlatformerLedge.Variant
const VARIANT_SEED: int = 4826

var _failures: int = 0
var _last_landing: int = -1


func _initialize() -> void:
	await process_frame
	_test_variant_schedule()
	await _test_variant_surfaces()
	await _test_runup_exit()
	await _test_reveal_visibility()
	await _test_motion_variants()
	await _test_transport_crumble()
	await _test_timed_variants()
	await _test_consumed_ledge_retirement()
	await _test_idle_crumble()
	await _test_climb_and_fall()
	await _test_milestone_cycling()
	await _test_countdown()
	quit(1 if _failures > 0 else 0)


func _test_variant_schedule() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.call("_build_through", 339)
	var ledges: Node2D = run.get_node("Ledges")
	var sequence: PackedInt32Array = PackedInt32Array()
	var cycle: Array[PlatformerLedge.Variant] = []
	var first_cycle: Array[PlatformerLedge.Variant] = []
	var window_counts: Dictionary[int, int] = {}
	var previous_variant: int = -3
	for ledge: PlatformerLedge in ledges.get_children():
		var index: int = ledge.height_index
		_expect(index == sequence.size(), "Every height should have exactly one route ledge.")
		sequence.append(ledge.variant)
		if ledge.variant == KIND.STANDARD:
			continue
		_expect(index >= 24, "The opening should stay standard.")
		_expect(not cycle.has(ledge.variant), "Each shuffle must draw every type before repeating.")
		cycle.append(ledge.variant)
		if cycle.size() == KIND.size() - 1:
			if first_cycle.is_empty():
				first_cycle.assign(cycle)
			cycle.clear()
		_expect(index - previous_variant >= 3, "Variants need two standard ledges between them.")
		previous_variant = index
		_expect(
			index % 50 != 0 and not (index >= 120 and index % 7 == 0)
			and not (index >= 220 and index % 7 == 5),
			"Milestones, recovery ledges and pinpoint ledges should stay standard.",
		)
		var band_start: int = 24 if index < 120 else (120 if index < 220 else 220)
		var window: int = index - (index - band_start) % 20
		window_counts[window] = window_counts.get(window, 0) + 1
	_expect_variant_geometry(ledges)
	_expect(first_cycle.size() == KIND.size() - 1, "The first shuffle must include every type.")
	for start: int in window_counts:
		var cap: int = 2 if start < 120 else (3 if start < 220 else 4)
		_expect(window_counts[start] <= cap, "A variant window should not exceed its density cap.")
	_expect(
		window_counts.get(24, 0) == 2 and window_counts.get(120, 0) == 3
		and window_counts.get(220, 0) == 4,
		"The teaching, intermediate and late bands should reach their target densities.",
	)
	run.free()

	var rebuilt: PlatformerRun = RUN_SCENE.instantiate()
	rebuilt.variant_seed = VARIANT_SEED
	root.add_child(rebuilt)
	for limit: int in [40, 134, 220, 339]:
		rebuilt.call("_build_through", limit)
	var rebuilt_ledges: Node2D = rebuilt.get_node("Ledges")
	for ledge: PlatformerLedge in rebuilt_ledges.get_children():
		_expect(ledge.variant == sequence[ledge.height_index], "Build order changed the variant.")
	rebuilt.free()

	for seed_value: int in [1, 42, 81273]:
		var alternate: PlatformerRun = RUN_SCENE.instantiate()
		alternate.course_seed = seed_value
		alternate.variant_seed = seed_value
		root.add_child(alternate)
		alternate.call("_build_through", 339)
		_expect_variant_geometry(alternate.get_node("Ledges"))
		alternate.free()

	var random_orders: Dictionary[Array, bool] = {}
	for attempt: int in range(4):
		var random_run: PlatformerRun = RUN_SCENE.instantiate()
		root.add_child(random_run)
		random_run.call("_build_through", 110)
		var random_ledges: Node2D = random_run.get_node("Ledges")
		var order: Array[PlatformerLedge.Variant] = []
		for ledge: PlatformerLedge in random_ledges.get_children():
			if ledge.variant != KIND.STANDARD:
				order.append(ledge.variant)
			if order.size() == KIND.size() - 1:
				break
		random_orders[order] = true
		random_run.free()
	_expect(random_orders.size() > 1, "Default runs should not reuse a fixed platform order.")


func _first_variant(ledges: Node2D, variant: PlatformerLedge.Variant) -> PlatformerLedge:
	for ledge: PlatformerLedge in ledges.get_children():
		if ledge.variant == variant:
			return ledge
	push_error("Test course is missing platform variant %s." % KIND.find_key(variant))
	return null


func _expect_variant_geometry(ledges: Node2D) -> void:
	for index: int in range(1, ledges.get_child_count() - 1):
		var ledge: PlatformerLedge = ledges.get_child(index)
		var previous: PlatformerLedge = ledges.get_child(index - 1)
		var following: PlatformerLedge = ledges.get_child(index + 1)
		if ledge.variant == KIND.REVEAL:
			_expect(
				previous.hints_reveal and not ledge.visible and _is_solid(ledge),
				"Only the approach should show a hint; a hidden reveal must still be solid.",
			)
			var reach_x: float = absf(ledge.position.x - previous.position.x)
			reach_x -= (ledge.surface_width + previous.surface_width) * 0.5
			_expect(
				previous.surface_width >= 124.0 and is_equal_approx(reach_x, 72.0)
				and previous.position.y - ledge.position.y <= 46.0,
				"The reveal should be well outside the approach's footprint.",
			)
		if ledge.variant in [KIND.STICKY, KIND.REVERSAL]:
			var gap: float = absf(following.position.x - ledge.position.x)
			gap -= (following.surface_width + ledge.surface_width) * 0.5
			_expect(
				ledge.surface_width >= 160.0 and gap >= 63.0 and gap <= 77.0,
				"Sticky and reversal ledges should provide a run-up and a reachable exit gap.",
			)
		if ledge.variant == KIND.SPRING or ledge.variant == KIND.RHYTHM:
			_expect(
				previous.position.y - following.position.y > 83.0 and ledge.get_child_count() == 2,
				"Spring and rhythm must not have a normal-jump or same-height bypass.",
			)
		if ledge.variant == KIND.SPRING:
			var spring_gap: float = absf(following.position.x - ledge.position.x)
			spring_gap -= (following.surface_width + ledge.surface_width) * 0.5
			_expect(
				ledge.position.y - following.position.y >= 100.0 and spring_gap >= 43.0,
				"The exit should require both a spring boost and sideways movement.",
			)
			if index + 2 < ledges.get_child_count():
				var above_exit: PlatformerLedge = ledges.get_child(index + 2)
				_expect(
					ledge.position.y - above_exit.position.y >= 174.0,
					"A spring should not be able to skip its offset exit.",
				)
		if ledge.variant != KIND.MOVING and ledge.variant != KIND.KICKBACK:
			continue
		var entry: float = ledge.position.x
		var exit: float = entry + ledge.travel
		var half_screen: float = 0.5 * float(
			ProjectSettings.get_setting("display/window/size/viewport_width")
		)
		_expect(
			absf(exit - entry) >= half_screen and minf(entry, exit) - ledge.surface_width * 0.5 >= 24.0
			and maxf(entry, exit) + ledge.surface_width * 0.5 <= 616.0,
			"The full half-screen crossing should stay inside the shaft.",
		)
		_expect(
			absf(previous.position.x - entry) <= (previous.surface_width + ledge.surface_width) * 0.5
			+ 42.01 and absf(following.position.x - exit)
			<= (following.surface_width + ledge.surface_width) * 0.5 + 42.01,
			"The lower ledge must reach the entry; the exit must reach the upper ledge.",
		)


func _test_variant_surfaces() -> void:
	var results: Array[Vector2] = []
	for variant: PlatformerLedge.Variant in [KIND.STANDARD, KIND.STICKY, KIND.REVERSAL]:
		var ledge: PlatformerLedge = LEDGE_SCENE.instantiate()
		ledge.variant = variant
		ledge.surface_width = 400.0
		var hero: PlatformerHero = _spawn_variant_hero(ledge)
		await _frames(8)
		Input.action_press(&"move_right")
		await _frames(30)
		Input.action_release(&"move_right")
		if variant == KIND.REVERSAL:
			_expect(hero.velocity.x < 0.0, "Right should move left on a reversal ledge.")
			Input.action_press(&"move_left")
			await _frames(24)
			Input.action_release(&"move_left")
			_expect(hero.velocity.x > 0.0, "Left should move right on a reversal ledge.")
		var run_speed: float = hero.velocity.x
		var stop_x: float = hero.position.x
		await _frames(4)
		results.append(Vector2(run_speed, hero.position.x - stop_x))
		if variant == KIND.REVERSAL:
			Input.action_press(&"move_left")
			await _frames(2)
		Input.action_press(&"jump")
		await _frames(3)
		_expect(hero.velocity.y < -400.0, "Surface traction should not reduce jump height.")
		if variant == KIND.REVERSAL:
			_expect(
				hero.velocity.x > 0.0,
				"Holding Left should still move right when jumping off a reversal ledge.",
			)
			Input.action_release(&"move_left")
		Input.action_release(&"jump")
		await _free_variant_hero(hero)
	_expect(
		results[1].x > 0.0 and results[1].x <= results[0].x / 3.0 and results[1].y < results[0].y,
		"Sticky ledges should cap running at a third of normal speed and stop the hero sooner.",
	)
	_expect(is_equal_approx(results[0].x, results[2].x), "Reversal must not change top speed.")

	var spring: PlatformerLedge = LEDGE_SCENE.instantiate()
	spring.variant = KIND.SPRING
	var spring_hero: PlatformerHero = _spawn_variant_hero(spring)
	var exit: PlatformerLedge = LEDGE_SCENE.instantiate()
	exit.position = Vector2(136.0, -132.0)
	spring.get_parent().add_child(exit)
	await _frames(23)
	_expect(
		spring_hero.position.y < exit.position.y and is_zero_approx(spring_hero.position.x),
		"The spring should launch vertically without steering input.",
	)
	await _frames(33)
	_expect(not spring_hero.is_on_floor(), "A vertical bounce should miss the offset exit.")
	for frame: int in range(20):
		if spring_hero.is_on_floor():
			break
		await physics_frame
	await _frames(8)
	Input.action_press(&"move_right")
	await _frames(49)
	Input.action_release(&"move_right")
	_expect(
		spring_hero.is_on_floor() and absf(spring_hero.position.y - exit.position.y) < 1.0,
		"Steering midair should reach the offset spring exit.",
	)
	await _free_variant_hero(spring_hero)


func _test_runup_exit() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.set_physics_process(false)
	var run_hero: PlatformerHero = run.get_node("Hero")
	run_hero.set_physics_process(false)
	run.call("_build_through", 110)
	var ledges: Node2D = run.get_node("Ledges")
	var fixtures: Array[PlatformerLedge] = []
	for variant: PlatformerLedge.Variant in [KIND.STICKY, KIND.REVERSAL]:
		var source: PlatformerLedge = _first_variant(ledges, variant)
		var target: PlatformerLedge = ledges.get_child(source.height_index + 1)
		var from: PlatformerLedge = LEDGE_SCENE.instantiate()
		from.variant = source.variant
		from.surface_width = source.surface_width
		var to: PlatformerLedge = LEDGE_SCENE.instantiate()
		to.surface_width = target.surface_width
		to.position = target.position - source.position
		fixtures.append(from)
		fixtures.append(to)
	run.free()
	for index: int in range(0, fixtures.size(), 2):
		var from: PlatformerLedge = fixtures[index]
		var to: PlatformerLedge = fixtures[index + 1]
		var hero: PlatformerHero = _spawn_variant_hero(from)
		from.get_parent().add_child(to)
		var action: StringName = &"move_right" if to.position.x > 0.0 else &"move_left"
		var ground_action: StringName = action
		if from.variant == KIND.REVERSAL:
			ground_action = &"move_left" if action == &"move_right" else &"move_right"
		await _frames(8)
		Input.action_press(ground_action)
		Input.action_press(&"jump")
		await _frames(40)
		_expect(hero.position.y > to.position.y + 8.0, "An immediate jump must miss the exit.")
		Input.action_release(&"jump")
		Input.action_release(ground_action)
		hero.position = Vector2(0.0, -4.0)
		hero.velocity = Vector2.ZERO
		await _frames(8)
		Input.action_press(ground_action)
		for frame: int in range(105):
			if absf(hero.position.x) >= from.surface_width * 0.5 - 12.0:
				break
			await physics_frame
		Input.action_press(&"jump")
		for frame: int in range(42):
			await physics_frame
			if absf(hero.position.x - to.position.x) < 6.0:
				Input.action_release(ground_action)
			if hero.is_on_floor() and absf(hero.position.y - to.position.y) < 1.0:
				break
		_expect(
			hero.is_on_floor() and absf(hero.position.y - to.position.y) < 1.0,
			"Approaching the takeoff edge should make the same exit reachable.",
		)
		Input.action_release(&"jump")
		Input.action_release(ground_action)
		if from.variant == KIND.REVERSAL:
			var landed_x: float = hero.position.x
			Input.action_press(&"move_right")
			await _frames(8)
			Input.action_release(&"move_right")
			_expect(hero.position.x > landed_x, "Right should move right again on the normal ledge.")
		await _free_variant_hero(hero)


func _test_reveal_visibility() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.set_physics_process(false)
	run.call("_build_through", 110)
	var ledges: Node2D = run.get_node("Ledges")
	var hero: PlatformerHero = run.get_node("Hero")
	var hidden: PlatformerLedge = _first_variant(ledges, KIND.REVEAL)
	var below: PlatformerLedge = ledges.get_child(hidden.height_index - 2)
	var approach: PlatformerLedge = ledges.get_child(hidden.height_index - 1)
	hero.position = below.position + Vector2.UP
	await _frames(8)
	Input.action_press(&"jump")
	await _frames(8)
	_expect(not hidden.visible, "Jumping from farther below must not reveal the ledge.")
	Input.action_release(&"jump")
	hero.position = approach.position + Vector2.UP
	hero.velocity = Vector2.ZERO
	await _frames(8)
	_expect(hero.is_on_floor() and not hidden.visible, "Standing on the approach is not enough.")
	var direction: float = signf(hidden.position.x - hero.position.x)
	var action: StringName = &"move_right" if direction > 0.0 else &"move_left"
	Input.action_press(action)
	Input.action_press(&"jump")
	await _frames(6)
	_expect(hidden.visible and not hero.is_on_floor(), "Jumping from the approach should reveal it.")
	await _frames(34)
	Input.action_release(action)
	Input.action_release(&"jump")
	_expect(
		hero.position.y > hidden.position.y + 8.0,
		"A center jump must miss even with full air input in the correct direction.",
	)

	hero.position = approach.position + Vector2.UP
	hero.velocity = Vector2.ZERO
	await _frames(8)
	_expect(not hidden.visible, "Returning to the approach should hide the missed ledge.")
	Input.action_press(action)
	for frame: int in range(40):
		if absf(hero.position.x - approach.position.x) >= approach.surface_width * 0.5 - 12.0:
			break
		await physics_frame
	Input.action_press(&"jump")
	for frame: int in range(45):
		await physics_frame
		if absf(hidden.position.x - hero.position.x) < 6.0:
			Input.action_release(action)
		if hero.is_on_floor() and absf(hero.position.y - hidden.position.y) < 1.0:
			break
	Input.action_release(action)
	Input.action_release(&"jump")
	_expect(
		hidden.visible and hero.is_on_floor() and absf(hero.position.y - hidden.position.y) < 1.0,
		"Taking off from the correct edge should reach the reveal and keep it visible.",
	)
	await physics_frame
	Input.action_press(&"jump")
	await _frames(5)
	_expect(not hidden.visible and _is_solid(hidden), "Jumping off hides it, without removing it.")
	Input.action_release(&"jump")
	await _frames(44)
	_expect(hero.is_on_floor() and hidden.visible, "Landing back on the hidden ledge reveals it.")
	Input.action_press(&"move_right")
	await _frames(30)
	Input.action_release(&"move_right")
	_expect(not hidden.visible and _is_solid(hidden), "Walking off also hides the ledge.")
	run.queue_free()
	await process_frame


func _test_motion_variants() -> void:
	for variant: PlatformerLedge.Variant in [KIND.MOVING, KIND.KICKBACK]:
		var ledge: PlatformerLedge = LEDGE_SCENE.instantiate()
		ledge.variant = variant
		ledge.travel = 320.0 if variant == KIND.MOVING else -320.0
		var hero: PlatformerHero = _spawn_variant_hero(ledge, -150.0)
		await _frames(20)
		_expect(
			not hero.is_on_floor()
			and (ledge.position.x > 10.0 if variant == KIND.MOVING else ledge.position.x == 0.0),
			"Only moving ledges should travel before contact.",
		)
		await _frames(12)
		_expect(hero.is_on_floor(), "The hero should land before the crossing.")
		var rider_offset: float = hero.position.x - ledge.position.x
		await _frames(110 if variant == KIND.MOVING else 93)
		_expect(
			hero.is_on_floor() and absf(ledge.position.x) >= 320.0
			and absf(hero.position.x - ledge.position.x - rider_offset) < 3.0,
			"Both ledges should carry the rider through the full half-screen crossing.",
		)
		await _frames(185)
		var expected: float = 0.0 if variant == KIND.MOVING else -320.0
		_expect(
			is_equal_approx(ledge.position.x, expected) and hero.is_on_floor(),
			"Moving ledges should return to entry; kickback should stay at its exit.",
		)
		await _free_variant_hero(hero)


func _test_transport_crumble() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.set_physics_process(false)
	run.call("_build_through", 110)
	var ledges: Node2D = run.get_node("Ledges")
	var ledge: PlatformerLedge = _first_variant(ledges, KIND.MOVING)
	var approach: PlatformerLedge = ledges.get_child(ledge.height_index - 1)
	run.set("_next_retirement", approach.height_index)
	run.call("_on_ledge_landed", approach)
	await _frames(144)
	run.call("_advance_crumble", 4.0)
	_expect(_is_solid(approach), "The approach should wait for the moving ledge to return.")
	run.set("_next_retirement", ledge.height_index)
	run.call("_on_ledge_landed", ledge)
	ledge.landed_on()
	run.call("_advance_crumble", 4.0)
	await _frames(144)
	_expect(
		is_instance_valid(ledge) and _is_solid(ledge),
		"The first crossing must not crumble under its rider before reaching the exit.",
	)
	await _frames(94)
	run.call("_advance_crumble", 0.0)
	await _frames(53)
	_expect(not is_instance_valid(ledge), "Normal crumble should resume after the first crossing.")
	run.queue_free()
	await process_frame


func _test_timed_variants() -> void:
	var single_use: PlatformerLedge = LEDGE_SCENE.instantiate()
	single_use.variant = KIND.SINGLE_USE
	var hero: PlatformerHero = _spawn_variant_hero(single_use, 14.0)
	var art: NinePatchRect = single_use.get_node("Art")
	hero.velocity.y = -250.0
	Input.action_press(&"jump")
	await _frames(12)
	_expect(
		hero.position.y < 0.0 and art.modulate == Color.WHITE,
		"Jumping through a single-use ledge should not spend it.",
	)
	Input.action_release(&"jump")
	for frame: int in range(45):
		if hero.is_on_floor():
			break
		await physics_frame
	_expect(hero.is_on_floor(), "The single-use ledge should support the first landing.")
	await _frames(12)
	_expect(
		_is_solid(single_use) and art.modulate != Color.WHITE,
		"A single-use ledge should warn before losing support.",
	)
	await _frames(45)
	_expect(not is_instance_valid(single_use), "A spent ledge must not regain its collision.")
	await _free_variant_hero(hero)

	var rhythm: PlatformerLedge = LEDGE_SCENE.instantiate()
	rhythm.variant = KIND.RHYTHM
	var rhythm_hero: PlatformerHero = _spawn_variant_hero(rhythm)
	await _frames(90)
	_expect(rhythm_hero.is_on_floor(), "A solid rhythm ledge should support the hero.")
	await _frames(28)
	_expect(
		not _is_solid(rhythm) and rhythm_hero.position.y > 10.0,
		"A phased-out rhythm ledge should really lose collision.",
	)
	await _frames(32)
	_expect(_is_solid(rhythm), "A rhythm ledge should restore collision on the next beat.")
	await _free_variant_hero(rhythm_hero)


func _test_consumed_ledge_retirement() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.set_physics_process(false)
	run.call("_build_through", 110)
	var ledges: Node2D = run.get_node("Ledges")
	var single_use: PlatformerLedge = _first_variant(ledges, KIND.SINGLE_USE)
	var following: PlatformerLedge = ledges.get_child(single_use.height_index + 1)
	run.set("_next_retirement", single_use.height_index)
	single_use.landed_on()
	run.call("_on_ledge_landed", following)
	run.call("_advance_crumble", 4.0)
	await _frames(52)
	_expect(
		not is_instance_valid(single_use) and not is_instance_valid(following),
		"Spending a ledge must not stall normal retirement at its index.",
	)
	run.queue_free()
	await process_frame


func _spawn_variant_hero(ledge: PlatformerLedge, start_y: float = -4.0) -> PlatformerHero:
	var fixture: Node2D = Node2D.new()
	fixture.add_child(ledge)
	var hero: PlatformerHero = HERO_SCENE.instantiate()
	hero.position.y = start_y
	fixture.add_child(hero)
	root.add_child(fixture)
	return hero


func _free_variant_hero(hero: PlatformerHero) -> void:
	hero.get_parent().queue_free()
	await process_frame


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
	run.variant_seed = VARIANT_SEED
	run.duration_seconds = 480 # The bot centers each landing before lining up the next jump.
	root.add_child(run)
	run.show_hero(HeroData.create("Climb smoke"))
	var hero: PlatformerHero = run.get_node("Hero")
	hero.ledge_landed.connect(_on_ledge_landed)
	var ledges: Node2D = run.get_node("Ledges")
	var score: Label = run.get_node("%Score")
	var milestone_plate: PanelContainer = run.get_node("%MilestonePlate")
	var milestone_label: Label = run.get_node("%MilestoneLabel")
	var high_index: int = 334 # Stop on a standard ledge to measure the clock-driven crumble.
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
		var launch_x: float = previous.position.x
		var landing_x: float = target.position.x
		if previous.travel != 0.0:
			launch_x = previous.dock_position(false)
		if target.travel != 0.0:
			landing_x = target.dock_position(true)
		var shift: float = absf(landing_x - launch_x)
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
			_expect(target.surface_width >= 112.0, "Recovery ledges should still be wide.")
			if previous.variant not in [KIND.STICKY, KIND.REVERSAL, KIND.SPRING]:
				_expect(shift <= 64.0, "Recovery ledges should be easy to reach from normal jumps.")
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
	if source.travel != 0.0:
		var exit_x: float = source.dock_position(false)
		for step: int in range(375):
			if absf(source.position.x - exit_x) <= 2.0 or not hero.is_on_floor():
				break
			await physics_frame
	var target_x: float = target.dock_position(true) if target.travel != 0.0 else target.position.x
	var index: int = target.height_index
	var direction: float = signf(target_x - hero.position.x)
	var reversed: bool = source.variant == KIND.REVERSAL
	var input_direction: float = -direction if reversed else direction
	var action: StringName = &"move_right" if input_direction > 0.0 else &"move_left"
	var key: Key = KEY_W if index == 1 else (KEY_UP if index == 2 else KEY_NONE)
	var track_target: bool = target.variant in [KIND.MOVING, KIND.KICKBACK, KIND.SPRING, KIND.RHYTHM]
	track_target = track_target or source.variant == KIND.SPRING or source.travel != 0.0
	if not track_target:
		Input.action_press(action)
	if source.variant != KIND.SPRING and absf(target_x - hero.position.x) > 90.0:
		# Long jumps need a takeoff near the ledge's edge, not from its center.
		Input.action_press(action)
		var runup: float = maxf(0.0, source.surface_width * 0.5 - 12.0)
		var runup_frames: int = 140 if source.variant in [KIND.STICKY, KIND.REVERSAL] else 26
		for step: int in range(runup_frames):
			var launch_x: float = source.position.x + direction * runup
			if direction * (launch_x - hero.position.x) <= 1.0 or not hero.is_on_floor():
				break
			await physics_frame
		_expect(
			hero.is_on_floor(),
			"Ledge %d should allow a grounded takeoff (source %d, x %.1f, hero %.1f, vx %.1f)."
			% [index, source.variant, source.position.x, hero.position.x, hero.velocity.x],
		)
	if target.variant == KIND.RHYTHM:
		Input.action_release(action)
		for step: int in range(146):
			if _is_solid(target) and target.time_until_phase_change() >= 0.95:
				break
			if not hero.is_on_floor():
				break
			await physics_frame
	if target.variant == KIND.MOVING:
		Input.action_release(action)
		var previous_distance: float = INF
		for step: int in range(375):
			var distance: float = absf(target.position.x - target_x)
			if (distance <= 15.0 and distance <= previous_distance) or not hero.is_on_floor():
				break
			previous_distance = distance
			await physics_frame
	if key != KEY_NONE:
		_set_key(key, true)
	else:
		Input.action_press(&"jump")
	for frame: int in range(65 if source.variant == KIND.SPRING else 45):
		if track_target:
			var offset: float = target.position.x - hero.position.x
			var reversed_now: bool = reversed
			if _last_landing == index:
				reversed_now = target.variant == KIND.REVERSAL
			if reversed_now:
				offset = -offset
			Input.action_release(&"move_left")
			Input.action_release(&"move_right")
			if absf(offset) > 5.0:
				Input.action_press(&"move_right" if offset > 0.0 else &"move_left")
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
		if _last_landing == index and (target.travel != 0.0 or target.variant == KIND.SPRING
				or absf(hero.position.x - target.position.x) <= 6.0):
			break
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	if key != KEY_NONE:
		_set_key(key, false)
	else:
		Input.action_release(&"jump")
	if target.variant != KIND.SPRING:
		await physics_frame


func _expect_quick_crumbles(ledges: Node2D, reached: int) -> void:
	var previous_count: int = _reached_ledges(ledges, reached)
	var first_frame: int = -1
	for frame: int in range(170):
		await physics_frame
		var count: int = _reached_ledges(ledges, reached)
		if count < previous_count:
			if first_frame >= 0:
				_expect(
					absi(frame - first_frame - 69) <= 3,
					"High ledges should crumble about 1.15s apart (%d ticks)." % (frame - first_frame),
				)
				return
			first_frame = frame
			previous_count = count
	_expect(false, "At least two high ledges should crumble without any movement.")


func _reached_ledges(ledges: Node2D, reached: int) -> int:
	var count: int = 0
	for ledge: PlatformerLedge in ledges.get_children():
		if ledge.height_index <= reached and ledge.variant != KIND.SINGLE_USE:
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
