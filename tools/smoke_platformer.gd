## Run with Godot --headless --fixed-fps 60 --script res://tools/smoke_platformer.gd.
extends SceneTree

enum RockCrossing { WAIT, RUSH, LOWER_LEDGE, UPPER_LEDGE, BELOW_CROSSING }
enum FlameCrossing { WAIT, RUSH, IDLE }

const RUN_SCENE: PackedScene = preload("res://scenes/quests/platformer_run.tscn")
const HERO_SCENE: PackedScene = preload("res://scenes/quests/platformer_hero.tscn")
const LEDGE_SCENE: PackedScene = preload("res://scenes/quests/platformer_ledge.tscn")
const VOLLEY_SCENE: PackedScene = preload("res://scenes/quests/platformer_arrow_volley.tscn")
const FLAME_VENT_SCENE: PackedScene = preload("res://scenes/quests/platformer_flame_vent.tscn")
const KIND = PlatformerLedge.Variant
const COURSE_SEED: int = 4826
const VARIANT_SEED: int = 4826
const OPENING_SAMPLE: int = 20

var _failures: int = 0
var _last_landing: int = -1
var _rock_hits: int = 0
var _wall_hazard_hits: Array[float] = []
var _shot_headings: Array[Vector2] = []


func _initialize() -> void:
	await process_frame
	_test_variant_schedule()
	_test_course_seeds()
	_test_rock_spacing()
	var rock_layout: Dictionary[int, Vector2] = await _test_rock_crossing(RockCrossing.WAIT)
	var replay_layout: Dictionary[int, Vector2] = await _test_rock_crossing(RockCrossing.LOWER_LEDGE)
	_expect(rock_layout == replay_layout, "The same course and variant seeds should repeat rocks.")
	await _test_rock_crossing(RockCrossing.UPPER_LEDGE)
	await _test_rock_crossing(RockCrossing.RUSH)
	await _test_rock_crossing(RockCrossing.BELOW_CROSSING)
	await _test_rock_shove_at_walls()
	await _test_arrow_crossing()
	await _test_arrow_hit()
	await _test_flame_crossing(FlameCrossing.WAIT)
	await _test_flame_crossing(FlameCrossing.RUSH)
	await _test_flame_crossing(FlameCrossing.IDLE)
	await _test_flame_warning_on_approach()
	await _test_flame_hits()
	await _test_repeating_flame()
	await _test_variant_surfaces()
	await _test_runup_exit(COURSE_SEED, VARIANT_SEED)
	await _test_runup_exit(42, 81273)
	await _test_sticky_crossing()
	await _test_reveal_visibility()
	await _test_motion_variants()
	await _test_counterweight_encounter()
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
	run.course_seed = COURSE_SEED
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


func _test_course_seeds() -> void:
	var opening_layouts: Dictionary[Array, bool] = {}
	var random_orders: Dictionary[Array, bool] = {}
	for attempt: int in range(8):
		var random_run: PlatformerRun = RUN_SCENE.instantiate()
		root.add_child(random_run)
		random_run.call("_build_through", 110)
		var random_ledges: Node2D = random_run.get_node("Ledges")
		opening_layouts[_geometry(random_ledges, OPENING_SAMPLE)] = true
		var order: Array[PlatformerLedge.Variant] = []
		for ledge: PlatformerLedge in random_ledges.get_children():
			if ledge.variant != KIND.STANDARD:
				order.append(ledge.variant)
			if order.size() == KIND.size() - 1:
				break
		random_orders[order] = true
		random_run.free()
	_expect(opening_layouts.size() > 1, "Default runs should vary the opening before any variants.")
	_expect(random_orders.size() > 1, "Default runs should not reuse a fixed platform order.")

	var original: PlatformerRun = RUN_SCENE.instantiate()
	original.course_seed = COURSE_SEED
	original.variant_seed = VARIANT_SEED
	root.add_child(original)
	original.call("_build_through", 339)
	var original_ledges: Node2D = original.get_node("Ledges")
	var rebuilt: PlatformerRun = RUN_SCENE.instantiate()
	rebuilt.course_seed = COURSE_SEED
	rebuilt.variant_seed = VARIANT_SEED
	root.add_child(rebuilt)
	for limit: int in [40, 18, 134, 78, 220, 339]:
		rebuilt.call("_build_through", limit)
	var rebuilt_ledges: Node2D = rebuilt.get_node("Ledges")
	_expect(
		_geometry(rebuilt_ledges, 340) == _geometry(original_ledges, 340)
		and _variants(rebuilt_ledges) == _variants(original_ledges),
		"Matching seeds must reproduce geometry and variants regardless of lookahead requests.",
	)
	rebuilt.free()

	for layout_seed: int in [1, 42, 81273, -7, COURSE_SEED]:
		for shuffle_seed: int in [1, 42, 81273, VARIANT_SEED]:
			var run: PlatformerRun = RUN_SCENE.instantiate()
			run.course_seed = layout_seed
			run.variant_seed = shuffle_seed
			root.add_child(run)
			run.call("_build_through", 551)
			var ledges: Node2D = run.get_node("Ledges")
			if layout_seed == COURSE_SEED:
				_expect(
					_geometry(ledges, OPENING_SAMPLE) == _geometry(original_ledges, OPENING_SAMPLE),
					"Changing only the variant seed must preserve the base opening.",
				)
			if shuffle_seed == VARIANT_SEED:
				_expect(
					_variants(ledges).slice(0, 340) == _variants(original_ledges),
					"Changing only the layout seed must preserve the variant schedule.",
				)
			_expect_variant_geometry(ledges)
			_expect_jump_geometry(run, ledges)
			run.free()
	original.free()


func _test_rock_spacing() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	var crossings: Dictionary[int, Vector2] = run.get("_rock_crossings")
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = COURSE_SEED
	var bands_seen: Dictionary[int, bool] = {}
	var next_slot: int = 0
	for index: int in range(PlatformerRun.LOOKAHEAD, 380):
		run.call("_build_through", index + 1)
		if not crossings.has(index - 1):
			continue
		var minimum_gap: int = 12 if index < 120 else (10 if index < 220 else 8)
		_expect(index >= next_slot, "Rock crossings must not jump the seeded spacing gate.")
		next_slot = index + random.randi_range(minimum_gap, minimum_gap + 4)
		_expect(run.get("_next_rock_slot") == next_slot,
			"Rock crossing at ledge %d should schedule its next slot in the right band." % index)
		bands_seen[minimum_gap] = true
	_expect(bands_seen.size() == 3, "The seeded route should exercise all rock spacing bands.")
	run.free()


func _test_rock_crossing(crossing: RockCrossing) -> Dictionary[int, Vector2]:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.call("_build_through", 380)
	var crossings: Dictionary[int, Vector2] = run.get("_rock_crossings")
	var schedule: Dictionary[int, Vector2] = crossings.duplicate()
	var indices: Array[int] = crossings.keys()
	indices.sort()
	if indices.is_empty():
		_expect(false, "The climb should contain boulder crossings.")
		run.free()
		return schedule
	var index: int = indices[0]
	_expect(index >= 39 and index < 60, "The first boulder should arrive after the warm-up.")
	_expect(indices.back() >= 320, "Boulders should still appear among narrow late ledges.")
	var ledges: Node2D = run.get_node("Ledges")
	if crossing in [RockCrossing.WAIT, RockCrossing.RUSH, RockCrossing.BELOW_CROSSING]:
		var found_exposed_approach: bool = false
		var sheltered_index: int = -1
		for candidate: int in indices:
			var candidate_approach: PlatformerLedge = _find_ledge(ledges, candidate)
			var lane: Vector2 = schedule[candidate]
			var offset: float = absf(candidate_approach.position.x - lane.x)
			if offset < lane.y * 0.5:
				found_exposed_approach = true
			elif sheltered_index == -1 and offset >= lane.y * 0.5 + 12.0:
				sheltered_index = candidate
		if crossing == RockCrossing.WAIT:
			_expect(found_exposed_approach, "A boulder may fall through the approach ledge itself.")
		_expect(sheltered_index != -1, "This scenario needs an approach outside the fall path.")
		if sheltered_index == -1:
			run.free()
			return schedule
		index = sheltered_index
	var approach: PlatformerLedge = _find_ledge(ledges, index)
	var lower: PlatformerLedge = _find_ledge(ledges, index + 1)
	var upper: PlatformerLedge = _find_ledge(ledges, index + 2)
	var start: PlatformerLedge = (
		_find_ledge(ledges, index - 2) if crossing == RockCrossing.RUSH else approach
	)
	var hero: PlatformerHero = run.get_node("Hero")
	var camera: Camera2D = run.get_node("Camera")
	camera.position.y = start.position.y - PlatformerRun.CAMERA_LEAD
	camera.reset_smoothing()
	camera.force_update_scroll()
	hero.position = start.position + Vector2.UP * 2.0
	hero.ledge_landed.connect(_on_ledge_landed)
	_rock_hits = 0
	await _frames(5)
	var rock: PlatformerRock = run.get_node_or_null("Rocks/PlatformerRock")
	_expect(_standing_on(hero, start) and rock != null and rock.monitoring,
		"The boulder should start falling from above before the crossing.")
	var volleys: Node2D = run.get_node("Volleys")
	_expect(volleys.get_child_count() == 0, "A volley should not overlap a boulder crossing.")
	var vents: Node2D = run.get_node("FlameVents")
	_expect(vents.get_child_count() == 0, "A vent should not overlap a boulder crossing.")
	if rock == null:
		run.free()
		return schedule
	var shape: CollisionShape2D = rock.get_node("CollisionShape2D")
	var bounds: Rect2 = shape.shape.get_rect()
	var initial_drop: float = lower.position.y - (rock.position.y + bounds.end.y)
	_expect(initial_drop >= 330.0, "The boulder should start several ledges above the crossing.")
	rock.hero_struck.connect(_on_rock_struck)
	if crossing == RockCrossing.RUSH:
		var source: PlatformerLedge = start
		for target_index: int in range(start.height_index + 1, upper.height_index + 1):
			var target: PlatformerLedge = _find_ledge(ledges, target_index)
			await _jump_to(hero, source, target)
			if _rock_hits > 0 or _last_landing != target_index:
				break
			source = target
		_expect(_rock_hits > 0, "Continuing uphill immediately should run into the boulder.")
		run.free()
		return schedule
	var landing: PlatformerLedge = upper if crossing == RockCrossing.UPPER_LEDGE else lower
	var waiting: bool = crossing == RockCrossing.WAIT
	var below: bool = crossing == RockCrossing.BELOW_CROSSING
	var doll: PaperDoll = hero.get_node("PaperDoll")
	var away: float = 0.0
	if waiting:
		while int(run.get("_next_retirement")) < index:
			var oldest: PlatformerLedge = run.call("_remove_oldest")
			oldest.queue_free()
			run.call("_skip_consumed_ledges")
		run.set("_crumble_progress", 1.0)
	elif not below:
		var side: float = 1.0 if landing == upper else -1.0
		hero.position = landing.position + Vector2(side * (landing.surface_width * 0.5 - 9.0), -2)
		hero.velocity = Vector2.ZERO
		away = signf(hero.position.x - rock.position.x)
		doll.set_facing_right(away > 0.0)
	var viewport_bottom: float = rock.get_viewport_rect().end.y
	var saw_release: bool = false
	var cleared_edge: bool = false
	var flashed_on_hit: bool = false
	var entered_below: bool = false
	var last_screen_top: float = 0.0
	var fall_frames: int = 0
	var clock: Timer = run.get_node("Clock")
	var time_before: float = clock.time_left
	for frame: int in range(220):
		if is_instance_valid(rock) and rock.monitoring:
			fall_frames += 1
			var on_screen: Transform2D = rock.get_global_transform_with_canvas()
			last_screen_top = (on_screen * Vector2(0, bounds.position.y)).y
			if not saw_release:
				saw_release = true
				var screen_bottom: Vector2 = on_screen * Vector2(0, bounds.end.y)
				_expect(screen_bottom.y <= 3.0, "The boulder should enter from above the screen.")
			if saw_release and not bool(run.get("_rock_passing")):
				if waiting:
					break
				if below and not entered_below:
					entered_below = true
					hero.set_physics_process(false)
					hero.position = Vector2(rock.position.x, lower.position.y + 75.0)
		elif saw_release and below:
			break
		if _rock_hits > 0 and not below:
			flashed_on_hit = flashed_on_hit or doll.modulate != Color.WHITE
			Input.action_release(&"move_left")
			Input.action_release(&"move_right")
			var inward: float = landing.position.x - hero.position.x
			Input.action_press(&"move_right" if inward > 0.0 else &"move_left")
			if -away * inward >= landing.surface_width * 0.5 + 24.0 and not hero.is_on_floor():
				cleared_edge = true
				break
		await physics_frame
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	_expect(saw_release, "The boulder should be active during its fall.")
	if waiting:
		_expect(fall_frames >= 95, "The boulder should travel through several ledges.")
		_expect(clock.time_left < time_before - 0.7, "Waiting should not pause the run clock.")
		_expect(_rock_hits == 0 and _standing_on(hero, approach),
			"A sheltered approach should stay solid during the entire fall.")
		await _frames(8)
		_expect(_standing_on(hero, approach), "Crumble should leave a jump window after the fall.")
		await _jump_to(hero, approach, lower)
		_expect(_last_landing == lower.height_index, "The crossing should be clear after waiting.")
	elif below:
		_expect(entered_below and _rock_hits == 1,
			"A hero in the fall path below the crossing should still take a hit.")
		_expect(not is_instance_valid(rock) and last_screen_top >= viewport_bottom - 10.0,
			"The boulder should not despawn until it has fallen off the bottom of the screen.")
	else:
		_expect(_rock_hits == 1 and cleared_edge,
			"The boulder should throw the hero away from it and past ledge %d."
			% landing.height_index)
		_expect(flashed_on_hit, "A boulder hit should flash the hero red.")
	_expect(not crossings.has(index), "The same crossing should not arm a second boulder.")
	run.free()
	return schedule


func _on_rock_struck(_boulder_x: float) -> void:
	_rock_hits += 1


func _test_rock_shove_at_walls() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	root.add_child(run)
	var hero: PlatformerHero = run.get_node("Hero")
	for away: float in [-1.0, 1.0]:
		var start_x: float = 26.0 if away < 0.0 else 614.0
		hero.position = Vector2(start_x, PlatformerRun.START.y - 100.0)
		hero.velocity = Vector2.ZERO
		await physics_frame
		hero.shove_off_ledge(start_x - away * 16.0, Vector2(start_x - 8.0, start_x + 8.0))
		await _frames(3)
		var wall_x: float = hero.position.x
		_expect(away * (wall_x - start_x) >= 4.0 and hero.is_on_wall(),
			"An airborne hit should push away from the boulder even near a wall.")
		await _frames(12)
		_expect(is_equal_approx(hero.position.x, wall_x) and is_zero_approx(hero.velocity.x),
			"The wall should stop the shove without reversing it.")
	run.free()


func _geometry(ledges: Node2D, count: int) -> Array[Vector4]:
	var geometry: Array[Vector4] = []
	for index: int in mini(count, ledges.get_child_count()):
		var ledge: PlatformerLedge = ledges.get_child(index)
		geometry.append(Vector4(ledge.position.x, ledge.position.y, ledge.surface_width, ledge.travel))
	return geometry


func _variants(ledges: Node2D) -> PackedInt32Array:
	var variants: PackedInt32Array = PackedInt32Array()
	for ledge: PlatformerLedge in ledges.get_children():
		variants.append(ledge.variant)
	return variants


func _expect_jump_geometry(run: PlatformerRun, ledges: Node2D) -> void:
	var hero: PlatformerHero = run.get_node("Hero")
	var last_counterweight: int = -3
	for index: int in range(1, ledges.get_child_count()):
		var source: PlatformerLedge = ledges.get_child(index - 1)
		var target: PlatformerLedge = ledges.get_child(index)
		if target.variant == KIND.COUNTERWEIGHT:
			last_counterweight = index
		# The two moving-deck jumps use the authored geometry checked separately.
		if index - last_counterweight in [1, 2]:
			continue
		var rise: float = source.position.y - target.position.y
		var gap: float = absf(target.position.x - (source.position.x + source.travel))
		gap -= (source.surface_width + target.surface_width) * 0.5
		var speed: float = (
			PlatformerLedge.SPRING_SPEED if source.variant == KIND.SPRING else hero.jump_speed
		)
		var apex: float = speed * speed / (2.0 * hero.gravity)
		var flight: float = speed / hero.gravity + sqrt(
			2.0 * maxf(0.0, apex - rise) / (hero.gravity * hero.FALL_GRAVITY_MULTIPLIER)
		)
		var context: String = "Ledge %d (course %d, variants %d)" % [
			index, run.course_seed, run.variant_seed,
		]
		_expect(
			rise <= apex and gap + 12.0 <= flight * hero.move_speed,
			"%s must be reachable (rise %.1f, edge gap %.1f)." % [context, rise, gap],
		)
		if index % PlatformerRun.MILESTONE_INTERVAL == 0:
			_expect(
				target.landmark != null and target.variant == KIND.STANDARD
				and target.surface_width >= target.landmark.data.platform_width
				and target.position.x - target.surface_width * 0.5 >= PlatformerRun.SHAFT_LEFT
				and target.position.x + target.surface_width * 0.5 <= PlatformerRun.SHAFT_RIGHT,
				"%s must fit its milestone landmark inside the shaft." % context,
			)
		elif index >= PlatformerRun.TRAVERSE_START and index % PlatformerRun.RECOVERY_INTERVAL == 0:
			_expect(
				target.variant == KIND.STANDARD and target.surface_width >= 112.0,
				"%s must remain a wide recovery ledge." % context,
			)
		elif (index >= PlatformerRun.PINPOINT_RAMP_END
				and index % PlatformerRun.RECOVERY_INTERVAL == 5 and not target.hints_reveal):
			_expect(
				target.variant == KIND.STANDARD and target.surface_width in [22.0, 24.0],
				"%s must retain its pinpoint landing width." % context,
			)


func _first_variant(ledges: Node2D, variant: PlatformerLedge.Variant) -> PlatformerLedge:
	for ledge: PlatformerLedge in ledges.get_children():
		if ledge.variant == variant:
			return ledge
	push_error("Test course is missing platform variant %s." % KIND.find_key(variant))
	return null


func _expect_variant_geometry(ledges: Node2D) -> void:
	var first: PlatformerLedge = _first_variant(ledges, KIND.COUNTERWEIGHT)
	if first == null:
		_expect(false, "The seeded course should contain a counterweight.")
		return
	var sample: int = first.height_index
	var sample_approach: PlatformerLedge = ledges.get_child(sample - 1)
	for index: int in range(1, ledges.get_child_count() - 1):
		var ledge: PlatformerLedge = ledges.get_child(index)
		var previous: PlatformerLedge = ledges.get_child(index - 1)
		var following: PlatformerLedge = ledges.get_child(index + 1)
		if ledge.variant == KIND.COUNTERWEIGHT and index + 2 < ledges.get_child_count():
			for offset: int in range(3):
				var step: PlatformerLedge = ledges.get_child(index + offset)
				var original: PlatformerLedge = ledges.get_child(sample + offset)
				var delta: Vector2 = step.position - previous.position
				var sample_delta: Vector2 = original.position - sample_approach.position
				var left: float = step.position.x - step.surface_width * 0.5
				var right: float = step.position.x + step.surface_width * 0.5
				var height: int = step.height_index
				_expect(
					is_equal_approx(absf(delta.x), absf(sample_delta.x))
					and is_equal_approx(delta.y, sample_delta.y)
					and step.surface_width == original.surface_width
					and left >= 24.0 and right <= 616.0,
					"Every pair should fit the shaft and reuse the proven crossing geometry.",
				)
				_expect(
					height % 50 != 0 and not (height >= 120 and height % 7 == 0)
					and not (height >= 220 and height % 7 == 5)
					and (offset == 0 or step.variant == KIND.STANDARD),
					"A counterweight must leave its partner and exit clear of other variants.",
				)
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
		if ledge.variant == KIND.STICKY:
			var heading: float = signf(ledge.position.x - previous.position.x)
			var entry_gap: float = absf(ledge.position.x - previous.position.x)
			entry_gap -= (previous.surface_width + ledge.surface_width) * 0.5
			_expect(
				heading * (following.position.x - ledge.position.x) > 0.0
				and entry_gap >= 50.0 and previous.position.y - ledge.position.y >= 60.0
				and following.position.x - following.surface_width * 0.5 >= 24.0
				and following.position.x + following.surface_width * 0.5 <= 616.0,
				"Sticky entry should land on the opposite side from a reachable exit.",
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


func _test_arrow_crossing() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	run.falling_rocks_enabled = false
	run.flame_vents_enabled = false
	root.add_child(run)
	run.call("_build_through", 60)
	var hero: PlatformerHero = run.get_node("Hero")
	var ledges: Node2D = run.get_node("Ledges")
	var volleys: Node2D = run.get_node("Volleys")
	var camera: Camera2D = run.get_node("Camera")
	var approach: PlatformerLedge = _find_ledge(ledges, 41)
	camera.position.y = approach.position.y - PlatformerRun.CAMERA_LEAD
	camera.reset_smoothing()
	camera.force_update_scroll()
	hero.position = approach.position + Vector2.UP * 2.0
	await _frames(5)
	var volley: PlatformerArrowVolley = volleys.get_child(0) if volleys.get_child_count() else null
	_expect(_standing_on(hero, approach) and volley != null,
		"Landing at an eligible approach should start a crossbow warning.")
	if volley == null:
		run.free()
		return
	var viewport_height: float = volley.get_viewport_rect().size.y
	var screen_y: float = volley.get_global_transform_with_canvas().origin.y
	_expect(screen_y > 0.0 and screen_y < viewport_height * 0.25,
		"The crossbow should appear near the top of the current view.")
	_shot_headings.clear()
	volley.child_entered_tree.connect(_on_volley_child_entered)
	hero.set_physics_process(false)
	await _frames(21)
	_expect(_shot_headings.is_empty(), "The crossbow should warn before any arrow launches.")
	hero.position += Vector2(30, -32)
	var first_aim: Vector2 = volley.global_position.direction_to(hero.center())
	await _frames(13)
	_expect(_shot_headings.size() == 1 and _shot_headings[0].is_equal_approx(first_aim)
		and first_aim.y > 0.0,
		"The first round should aim downward at the hero's position at release.")
	if volley.get_child_count() == 0:
		run.free()
		return
	var first: PlatformerVolleyArrow = volley.get_child(0)
	var previous: Vector2 = first.global_position
	var inward: float = 1.0 if volley.position.x < 320.0 else -1.0
	hero.position = volley.position + Vector2(130 * inward, -102)
	var second_aim: Vector2 = volley.global_position.direction_to(hero.center())
	await _frames(18)
	_expect(_shot_headings.size() == 3 and _shot_headings[2].is_equal_approx(first_aim)
		and is_instance_valid(first)
		and previous.direction_to(first.global_position).is_equal_approx(first_aim),
		"All shots in a round should share one straight trajectory, even if the hero moves.")

	for frame: int in range(75):
		if _shot_headings.size() >= 4:
			break
		await physics_frame
	_expect(_shot_headings.size() == 4 and _shot_headings[3].is_equal_approx(second_aim)
		and second_aim.y < 0.0,
		"The same crossbow should fire another round aimed at the hero's new position.")
	if _shot_headings.size() < 4:
		run.free()
		return
	var flying: PlatformerVolleyArrow = volley.get_child(-1)
	await _frames(5)
	camera.position.y = volley.position.y - viewport_height * 0.5 - 34.0
	camera.reset_smoothing()
	camera.force_update_scroll()
	previous = flying.global_position
	await _frames(3)
	_expect(is_instance_valid(flying) and flying.global_position.distance_to(previous) > 0.0,
		"A shot still in view should keep flying after the crossbow scrolls below the camera.")
	await _frames(140)
	_expect(_shot_headings.size() == 4 and not is_instance_valid(volley),
		"Once the crossbow scrolls below the camera, it should stop firing and clean up.")
	run.free()


func _test_arrow_hit() -> void:
	var hero: PlatformerHero = HERO_SCENE.instantiate()
	hero.position = Vector2(140, 180)
	root.add_child(hero)
	hero.set_physics_process(false)
	var volley: PlatformerArrowVolley = VOLLEY_SCENE.instantiate()
	volley.position = Vector2(260, 100)
	volley.aim_target = hero
	_wall_hazard_hits.clear()
	volley.hero_struck.connect(_on_wall_hazard_struck)
	volley.hero_struck.connect(hero.shove_from_volley)
	root.add_child(volley)
	await _frames(138)
	_expect(_wall_hazard_hits.size() == 2 and _wall_hazard_hits[0] < 0.0
		and _wall_hazard_hits[1] < 0.0
		and float(hero.get("_shove_velocity")) < 0.0,
		"Two leftward rounds should each hit once and shove the hero left.")
	volley.free()
	hero.free()


func _on_volley_child_entered(child: Node) -> void:
	if child is PlatformerVolleyArrow:
		_shot_headings.append(child.transform.x)


func _on_wall_hazard_struck(hit_value: float) -> void:
	_wall_hazard_hits.append(hit_value)


func _test_flame_crossing(crossing: FlameCrossing) -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.call("_build_through", 125)
	var hero: PlatformerHero = run.get_node("Hero")
	var ledges: Node2D = run.get_node("Ledges")
	var camera: Camera2D = run.get_node("Camera")
	var vents: Node2D = run.get_node("FlameVents")
	var approach: PlatformerLedge = null
	var vent: PlatformerFlameVent = null
	for index: int in range(PlatformerRun.WARMUP_END - 1, 121):
		approach = _find_ledge(ledges, index)
		camera.position.y = approach.position.y - PlatformerRun.CAMERA_LEAD
		camera.reset_smoothing()
		camera.force_update_scroll()
		hero.position = approach.position + Vector2.UP * 2.0
		hero.velocity = Vector2.ZERO
		await _frames(5)
		if vents.get_child_count() > 0:
			vent = vents.get_child(0)
			break
	_expect(vent != null, "The seeded climb should offer a vent with all hazards enabled.")
	if vent == null:
		run.free()
		return
	var index: int = approach.height_index
	var target: PlatformerLedge = _find_ledge(ledges, index + 1)
	var volleys: Node2D = run.get_node("Volleys")
	var rocks: Node2D = run.get_node("Rocks")
	_expect(index > PlatformerRun.WARMUP_END and approach.variant == KIND.STANDARD
		and target.variant == KIND.STANDARD and _standing_on(hero, approach),
		"A post-warmup landing should start the vent on a standard crossing.")
	_expect(volleys.get_child_count() == 0 and rocks.get_child_count() == 0,
		"The vent should not overlap other hazards.")
	var left: Node2D = run.get_node("Walls/Left")
	var right: Node2D = run.get_node("Walls/Right")
	var from_left: bool = vent.transform.x.x > 0.0
	var mount: Node2D = left if from_left else right
	var far_wall: Node2D = right if from_left else left
	var hitbox: CollisionShape2D = vent.get_node("CollisionShape2D")
	var extent: Rect2 = hitbox.shape.get_rect()
	_expect(is_equal_approx(vent.global_position.x, mount.global_position.x)
		and is_equal_approx(vent.to_global(Vector2(vent.reach, 0)).x, far_wall.global_position.x)
		and is_equal_approx(hitbox.to_global(Vector2(extent.end.x, 0)).x, far_wall.global_position.x),
		"The jet and its collision should extend all the way to the opposite wall.")
	_wall_hazard_hits.clear()
	vent.hero_struck.connect(_on_wall_hazard_struck)
	if crossing == FlameCrossing.RUSH:
		await _expect_flame_knockoff(hero, target, 1.0 if from_left else -1.0)
		run.free()
		return
	hero.ledge_landed.connect(_on_ledge_landed)
	while int(run.get("_next_retirement")) < index:
		var oldest: PlatformerLedge = run.call("_remove_oldest")
		oldest.queue_free()
		run.call("_skip_consumed_ledges")
	run.set("_crumble_progress", 1.0)
	var burst_end: float = vent.warning_seconds + vent.burst_seconds
	await _frames(ceili(burst_end * 60.0))
	_expect(_standing_on(hero, approach) and not bool(approach.get("_retiring"))
		and _wall_hazard_hits.is_empty(),
		"An overdue takeoff ledge should stay solid and safe until the fire clears.")
	if crossing == FlameCrossing.IDLE:
		await _frames(ceili(vent.clear_seconds * 60.0) + 2)
		_expect(is_instance_valid(vent) and bool(approach.get("_retiring")),
			"Idling through the clear window should release crumble without removing the vent.")
		run.free()
		return
	_last_landing = index
	await _jump_to(hero, approach, target)
	_expect(_last_landing == index + 1 and _wall_hazard_hits.is_empty(),
		"Waiting out the burst should leave time for a real jump without getting hit.")
	await _frames(2)
	_expect(not is_instance_valid(approach) or bool(approach.get("_retiring")),
		"Climbing past the vent should release the takeoff ledge to normal crumble.")
	run.free()


func _expect_flame_knockoff(hero: PlatformerHero, ledge: PlatformerLedge, away: float) -> void:
	hero.position = ledge.position + Vector2(-away * ledge.surface_width * 0.35, -2.0)
	hero.velocity = Vector2.ZERO
	await _frames(5)
	_expect(_standing_on(hero, ledge), "The hero should be on the landing before ignition.")
	for frame: int in 24:
		if not _wall_hazard_hits.is_empty():
			break
		await physics_frame
	var resist: StringName = &"move_left" if away > 0.0 else &"move_right"
	Input.action_press(resist)
	var cleared_ledge: bool = false
	for frame: int in 20:
		var offset: float = away * (hero.global_position.x - ledge.global_position.x)
		if offset > ledge.surface_width * 0.5 + 10.0 and not hero.is_on_floor():
			cleared_ledge = true
			break
		await physics_frame
	Input.action_release(resist)
	_expect(not _wall_hazard_hits.is_empty() and cleared_ledge,
		"The flame should throw a grounded hero off the ledge even against movement input.")


func _test_flame_warning_on_approach() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	run.falling_rocks_enabled = false
	run.arrow_volleys_enabled = false
	root.add_child(run)
	run.call("_build_through", PlatformerRun.WARMUP_END + PlatformerRun.LOOKAHEAD)
	var hero: PlatformerHero = run.get_node("Hero")
	var ledges: Node2D = run.get_node("Ledges")
	var vents: Node2D = run.get_node("FlameVents")
	var source: PlatformerLedge = _find_ledge(ledges, PlatformerRun.WARMUP_END)
	var approach: PlatformerLedge = _find_ledge(ledges, source.height_index + 1)
	var target: PlatformerLedge = _find_ledge(ledges, approach.height_index + 1)
	hero.ledge_landed.connect(_on_ledge_landed)
	hero.position = source.position + Vector2.UP * 2.0
	await _frames(5)
	_expect(_standing_on(hero, source) and vents.get_child_count() == 0,
		"The vent should not spend its warning before the incoming jump.")
	_wall_hazard_hits.clear()
	vents.child_entered_tree.connect(_on_flame_vent_armed, CONNECT_ONE_SHOT)
	await _jump_to(hero, source, approach)
	var vent: PlatformerFlameVent = vents.get_child(0) if vents.get_child_count() else null
	_expect(_standing_on(hero, approach) and _wall_hazard_hits.is_empty(),
		"The incoming jump should reach the takeoff ledge without a flame hit.")
	_expect(vent != null and bool(vent.call("_is_burning")),
		"The warning must already have played by the time the hero lands.")
	if vent != null and _standing_on(hero, approach):
		await _jump_to(hero, approach, target)
		_expect(not _wall_hazard_hits.is_empty(),
			"Jumping again immediately should hit the active jet.")
	run.free()


func _on_flame_vent_armed(child: Node) -> void:
	if child is PlatformerFlameVent:
		child.hero_struck.connect(_on_wall_hazard_struck)


func _test_flame_hits() -> void:
	for direction: float in [1.0, -1.0]:
		var vent: PlatformerFlameVent = FLAME_VENT_SCENE.instantiate()
		vent.position = Vector2(12 if direction > 0.0 else 628, 160)
		vent.rotation = 0.0 if direction > 0.0 else PI
		vent.reach = 616.0
		var distance: float = 60.0 if direction > 0.0 else vent.reach - 16.0
		var inside: Vector2 = vent.position + Vector2(direction * distance, 18.0)
		var outside: Vector2 = inside + Vector2.DOWN * 36.0
		var hero: PlatformerHero = HERO_SCENE.instantiate()
		hero.position = inside if direction > 0.0 else outside
		root.add_child(hero)
		hero.set_physics_process(false)
		_wall_hazard_hits.clear()
		vent.hero_struck.connect(_on_wall_hazard_struck)
		vent.hero_struck.connect(hero.shove_off_ledge.bind(Vector2(inside.x, inside.x)))
		root.add_child(vent)
		await _frames(18) # 0.30s: the warning is still safe.
		_expect(_wall_hazard_hits.is_empty(), "The flame warning must not shove the hero.")
		await _frames(9) # 0.45s: the flame should already be active.
		if direction < 0.0:
			await _frames(56) # Past the old 1.35s cutoff, but still inside the longer burst.
			_expect(_wall_hazard_hits.is_empty(), "A hero below the flame lane should stay safe.")
			hero.position = inside
			await _frames(3)
		_expect(_wall_hazard_hits == [vent.global_position.x]
			and signf(float(hero.get("_shove_velocity"))) == direction,
			"The jet should hit by 0.45s and still reach the far wall at 1.4s.")
		vent.free()
		hero.free()


func _test_repeating_flame() -> void:
	var fixture: Node2D = Node2D.new()
	root.add_child(fixture)
	var camera: Camera2D = Camera2D.new()
	camera.position = Vector2(320, 180)
	fixture.add_child(camera)
	camera.make_current()
	var vent: PlatformerFlameVent = FLAME_VENT_SCENE.instantiate()
	vent.position = Vector2(12, 160)
	var hero: PlatformerHero = HERO_SCENE.instantiate()
	hero.position = vent.position + Vector2(80, 18)
	fixture.add_child(hero)
	hero.set_physics_process(false)
	_wall_hazard_hits.clear()
	vent.hero_struck.connect(_on_wall_hazard_struck)
	fixture.add_child(vent)
	await _frames(30)
	_expect(_wall_hazard_hits.size() == 1, "Continuous contact should not hit every tick.")
	await _frames(42)
	_expect(_wall_hazard_hits.size() >= 3,
		"A hero who stays in the lane should take repeated hits in a single burst.")
	await _frames(28)
	var first_burst_hits: int = _wall_hazard_hits.size()
	await _frames(62)
	_expect(is_instance_valid(vent) and _wall_hazard_hits.size() == first_burst_hits,
		"The break and the next warning should be harmless even while the hero stays in range.")
	await _frames(24)
	_expect(_wall_hazard_hits.size() > first_burst_hits,
		"The same vent should fire again and hit the hero without requiring reentry.")
	camera.position.y = 160.0 - root.get_visible_rect().size.y * 0.5 - 32.0
	camera.force_update_scroll()
	await _frames(3)
	_expect(not is_instance_valid(vent), "A vent should stop once it scrolls below the camera.")
	fixture.free()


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


func _test_runup_exit(layout_seed: int, shuffle_seed: int) -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = layout_seed
	run.variant_seed = shuffle_seed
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


func _test_sticky_crossing() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	run.falling_rocks_enabled = false
	root.add_child(run)
	run.set_physics_process(false)
	run.call("_build_through", 340)
	var hero: PlatformerHero = run.get_node("Hero")
	var ledges: Node2D = run.get_node("Ledges")
	var early: PlatformerLedge = _first_variant(ledges, KIND.STICKY)
	var late: PlatformerLedge = null
	for ledge: PlatformerLedge in ledges.get_children():
		if ledge.height_index >= 220 and ledge.variant == KIND.STICKY:
			late = ledge
			break
	_expect(late != null, "The seeded late climb should have a sticky ledge.")
	for sticky: PlatformerLedge in [early, late]:
		if sticky == null:
			continue
		var approach: PlatformerLedge = _find_ledge(ledges, sticky.height_index - 1)
		var exit: PlatformerLedge = _find_ledge(ledges, sticky.height_index + 1)
		var direction: float = signf(sticky.position.x - approach.position.x)
		var action: StringName = &"move_right" if direction > 0.0 else &"move_left"
		hero.position = approach.position + Vector2.UP
		hero.velocity = Vector2.ZERO
		await _frames(8)
		Input.action_press(action)
		for frame: int in range(60):
			if not hero.is_on_floor():
				break
			await physics_frame
		await _frames(4)
		Input.action_press(&"jump")
		for frame: int in range(45):
			await physics_frame
			if _standing_on(hero, sticky):
				break
		Input.action_release(&"jump")
		Input.action_release(action)
		_expect(_standing_on(hero, sticky), "A full-speed coyote jump should reach the sticky ledge.")
		var landing_x: float = hero.position.x
		await physics_frame
		Input.action_press(action)
		for frame: int in range(40):
			if direction * (hero.position.x - landing_x) >= 32.0 or not _standing_on(hero, sticky):
				break
			await physics_frame
		_expect(_standing_on(hero, sticky), "There should still be sticky surface after a short walk.")
		await _jump_to_side_ledge(hero, exit, hero.position.x)
		_expect(
			int(run.get("_highest")) < exit.height_index,
			"Even a deep landing should require more than 32 px of sticky traversal.",
		)
		hero.position = Vector2(landing_x, sticky.position.y - 1.0)
		hero.velocity = Vector2.ZERO
		await _frames(8)
		var takeoff: float = sticky.position.x + direction * (sticky.surface_width * 0.5 - 12.0)
		await _jump_to_side_ledge(hero, exit, takeoff)
		_expect(_standing_on(hero, exit), "Walking across the sticky ledge should reach the exit.")
	run.queue_free()
	await process_frame


func _test_reveal_visibility() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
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
	var walk_off: StringName = &"move_right" if hidden.position.x < 320.0 else &"move_left"
	Input.action_press(walk_off)
	await _frames(30)
	Input.action_release(walk_off)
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


func _test_counterweight_encounter() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	root.add_child(run)
	run.show_hero(HeroData.create("Counterweight smoke"))
	var hero: PlatformerHero = run.get_node("Hero")
	hero.ledge_landed.connect(_on_ledge_landed)
	var ledges: Node2D = run.get_node("Ledges")
	var pairs: Dictionary[int, PlatformerCounterweight] = run.get("_counterweights")
	_expect(pairs.is_empty(), "The pair should not be at the starting ledge.")
	run.call("_build_through", 180)
	var near: PlatformerLedge = _first_variant(ledges, KIND.COUNTERWEIGHT)
	var start: int = near.height_index
	await _frames(8)
	var approach: PlatformerLedge = _find_ledge(ledges, 0)
	for index: int in range(1, start):
		var target: PlatformerLedge = _find_ledge(ledges, index)
		await _jump_to(hero, approach, target)
		if not _standing_on(hero, target):
			_expect(false, "The normal route should reach the first pair (missed %d)." % index)
			run.queue_free()
			await process_frame
			return
		approach = target

	var pair: PlatformerCounterweight = pairs[start]
	var far: PlatformerLedge = _find_ledge(ledges, start + 1)
	var exit: PlatformerLedge = _find_ledge(ledges, start + 2)
	var near_home: Vector2 = near.position
	var far_home: Vector2 = far.position
	var later: int = -1
	for index: int in pairs:
		if index > far.height_index:
			later = index
			break
	_expect(later > 0, "The seeded pool should create more than one pair.")
	await _frames(3)
	_expect(
		near.position == near_home and far.position == far_home,
		"The unloaded pair should start at rest beside the normal route.",
	)
	await _board_counterweight(hero, approach, near)
	_expect(_standing_on(hero, near), "The approach should reach the near deck.")
	run.set_physics_process(false)
	for step: int in range(start):
		if int(run.get("_next_retirement")) >= start:
			break
		run.call("_advance_crumble", 4.0)
	run.call("_advance_crumble", 4.0)
	_expect(
		pair.is_physics_processing() and pair.holds_crumble(),
		"Bottom-up crumble must give the first rider time to cross.",
	)
	await _frames(8)
	_expect(
		_standing_on(hero, near) and near.position.y > near_home.y
		and far.position.y < far_home.y
		and near.position.x == near_home.x and far.position.x == far_home.x,
		"The loaded near deck should carry the hero without either deck moving sideways.",
	)
	await _frames(24)
	_expect(
		_standing_on(hero, near) and far.position.y < far_home.y - 20.0,
		"Waiting for the decks should raise the far deck into the crossing position.",
	)
	await _cross_counterweight(hero, near, far, exit)
	_expect(_standing_on(hero, exit), "The raised deck should reach the exit ledge.")
	await _frames(195)
	_expect(
		near.position.is_equal_approx(near_home) and far.position.is_equal_approx(far_home),
		"Both decks should return to rest after the dismount window.",
	)
	run.call("_advance_crumble", 4.0)
	await _frames(12)
	var near_art: NinePatchRect = near.get_node("Art")
	var far_art: NinePatchRect = far.get_node("Art")
	_expect(
		near_art.modulate != Color.WHITE and far_art.modulate != Color.WHITE
		and _is_solid(near) and _is_solid(far),
		"Both required decks should warn before losing support together.",
	)
	await _frames(40)
	_expect(
		not is_instance_valid(pair) and not is_instance_valid(near) and not is_instance_valid(far)
		and _standing_on(hero, exit),
		"The pair should crumble without taking out the exit.",
	)
	_expect(
		pairs.has(later) and is_instance_valid(pairs[later]) and _is_solid(_find_ledge(ledges, later)),
		"Crumbling the first pair must leave later pairs intact.",
	)
	run.queue_free()
	await process_frame
	await _test_counterweight_retry()


func _test_counterweight_retry() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = 42
	run.variant_seed = 42
	root.add_child(run)
	run.set_physics_process(false)
	run.call("_build_through", 110)
	var hero: PlatformerHero = run.get_node("Hero")
	var ledges: Node2D = run.get_node("Ledges")
	var near: PlatformerLedge = _first_variant(ledges, KIND.COUNTERWEIGHT)
	var entry: PlatformerLedge = _find_ledge(ledges, near.height_index - 1)
	var far: PlatformerLedge = _find_ledge(ledges, near.height_index + 1)
	var exit: PlatformerLedge = _find_ledge(ledges, near.height_index + 2)
	var direction: float = signf(far.position.x - near.position.x)
	hero.position = entry.position + Vector2.UP
	await _frames(8)
	var entry_edge: float = entry.position.x + direction * (entry.surface_width * 0.5 - 2.0)
	await _jump_to_side_ledge(hero, far, entry_edge)
	_expect(int(run.get("_highest")) < far.height_index, "The approach must not skip the near deck.")
	hero.position = entry.position + Vector2.UP
	hero.velocity = Vector2.ZERO
	await _frames(82)
	var near_edge: float = near.position.x + direction * (near.surface_width * 0.5 - 2.0)
	hero.position = Vector2(near_edge, near.position.y - 1.0)
	hero.velocity = Vector2.ZERO
	for frame: int in range(8):
		await physics_frame
		if _standing_on(hero, near):
			break
	_expect(_standing_on(hero, near), "The skip attempt should start at the edge of A.")
	await _jump_to_side_ledge(hero, exit, hero.position.x)
	_expect(
		int(run.get("_highest")) < exit.height_index,
		"Even at its highest, A must not reach the exit ledge.",
	)

	hero.position = entry.position + Vector2.UP
	hero.velocity = Vector2.ZERO
	await _frames(82)
	hero.position = Vector2(near_edge, near.position.y - 1.0)
	hero.velocity = Vector2.ZERO
	for frame: int in range(8):
		await physics_frame
		if _standing_on(hero, near):
			break
	await _jump_to_side_ledge(hero, far, hero.position.x)
	_expect(_standing_on(hero, far), "A quick transfer should land on B while it is still low.")

	Input.action_press(&"jump")
	await _frames(48)
	Input.action_release(&"jump")
	_expect(
		_standing_on(hero, far) and int(run.get("_highest")) == far.height_index,
		"Transferring too soon must leave B too low to reach the exit.",
	)
	await _jump_to_side_ledge(hero, near, hero.position.x)
	_expect(_standing_on(hero, near), "The player should be able to jump back to A to retry.")
	await _frames(32)
	await _cross_counterweight(hero, near, far, exit)
	_expect(_standing_on(hero, exit), "After a retry, the raised deck should reach the exit.")
	run.queue_free()
	await process_frame


func _board_counterweight(
	hero: PlatformerHero, entry: PlatformerLedge, near: PlatformerLedge,
) -> void:
	var direction: float = signf(near.position.x - entry.position.x)
	var edge: float = entry.position.x + direction * (entry.surface_width * 0.5 - 15.0)
	await _jump_to_side_ledge(hero, near, edge)


func _cross_counterweight(
	hero: PlatformerHero, near: PlatformerLedge, far: PlatformerLedge, exit: PlatformerLedge,
) -> void:
	var direction: float = signf(far.position.x - near.position.x)
	var edge: float = near.position.x + direction * (near.surface_width * 0.5 - 2.0)
	await _jump_to_side_ledge(hero, far, edge)
	_expect(_standing_on(hero, far), "Waiting for the decks should make the transfer reachable.")
	await _frames(8)
	await _jump_to_side_ledge(hero, exit, hero.position.x)


func _jump_to_side_ledge(hero: PlatformerHero, target: PlatformerLedge, launch_x: float) -> void:
	var direction: float = signf(target.global_position.x - hero.global_position.x)
	var side: StringName = &"move_right" if direction > 0.0 else &"move_left"
	Input.action_press(side)
	for frame: int in range(45):
		if direction * (launch_x - hero.position.x) <= 0.0 or not hero.is_on_floor():
			break
		await physics_frame
	Input.action_press(&"jump")
	for frame: int in range(48):
		await physics_frame
		if direction * (target.global_position.x - hero.global_position.x) <= 6.0:
			Input.action_release(side)
		if _standing_on(hero, target):
			break
	Input.action_release(side)
	Input.action_release(&"jump")
	await _frames(4)


func _standing_on(hero: PlatformerHero, ledge: PlatformerLedge) -> bool:
	return hero.is_on_floor() and hero.get("_ground_ledge") == ledge


func _test_transport_crumble() -> void:
	var run: PlatformerRun = RUN_SCENE.instantiate()
	run.course_seed = COURSE_SEED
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
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	run.flame_vents_enabled = false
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
	run.course_seed = COURSE_SEED
	run.variant_seed = VARIANT_SEED
	run.falling_rocks_enabled = false # The route geometry bot does not dodge.
	run.arrow_volleys_enabled = false
	run.flame_vents_enabled = false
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
	var opening_samples: int = 0
	var finale_samples: int = 0
	var finale: Vector3 = Vector3.ZERO
	var counterweight_start: int = -3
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
		if target.variant == KIND.COUNTERWEIGHT:
			counterweight_start = target_index
		var crossing_step: int = target_index - counterweight_start
		var following: PlatformerLedge = _find_ledge(ledges, target_index + 1)
		var sticky_step: bool = (
			target.variant == KIND.STICKY or previous.variant == KIND.STICKY
			or (following != null and following.variant == KIND.STICKY)
		)
		if target_index <= 40 and crossing_step > 2 and not sticky_step:
			opening += dimensions
			opening_samples += 1
		elif target_index > high_index - 40 and crossing_step > 2 and not sticky_step:
			finale += dimensions
			finale_samples += 1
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
		if crossing_step == 1:
			await _frames(32)
			var direction: float = signf(target.position.x - previous.position.x)
			var edge: float = previous.position.x + direction * (previous.surface_width * 0.5 - 2.0)
			await _jump_to_side_ledge(hero, target, edge)
		elif crossing_step == 0:
			await _board_counterweight(hero, previous, target)
		elif crossing_step == 2:
			await _jump_to_side_ledge(hero, target, hero.position.x)
		else:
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
		var change: Vector3 = finale / float(finale_samples) - opening / float(opening_samples)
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
