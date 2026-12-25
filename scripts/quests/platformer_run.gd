class_name PlatformerRun
extends Node2D
## A timed climb scored by the highest ledge landed on; the run saves nothing.

signal finished

const LEDGE_SCENE: PackedScene = preload("res://scenes/quests/platformer_ledge.tscn")
const LANDMARK_SCENE: PackedScene = preload("res://scenes/quests/platformer_landmark.tscn")
const START: Vector2 = Vector2(124, 200)
const START_WIDTH: float = 140.0
const WARMUP_END: int = 40
const GAP_RAMP_START: int = 80
const TRAVERSE_START: int = 120
const COMBINATIONS_START: int = 220
const PINPOINT_RAMP_END: int = 280
const COURSE_RAMP_END: int = 320
const RECOVERY_INTERVAL: int = 7
const MILESTONE_INTERVAL: int = 50
const SHAFT_LEFT: float = 68.0
const SHAFT_RIGHT: float = 572.0
const COURSE_LEFT: float = 90.0
const COURSE_RIGHT: float = 550.0
const CAMERA_LEAD: float = 20.0
const LOOKAHEAD: int = 5
const FALL_DISTANCE: float = 168.0
const BANNER_FADE_IN: float = 0.2
const BANNER_HOLD: float = 2.2
const BANNER_FADE_OUT: float = 0.5

const _FIRST_VARIANT: int = 24
const _VARIANT_WINDOW: int = 20
const _VARIANT_SPACING: int = 3
const _VARIANT_MIN_WIDTH: float = 88.0
const _SPRING_MAX_WIDTH: float = 108.0
const _RUNUP_WIDTH: float = 160.0
const _STICKY_APPROACH_WIDTH: float = 120.0
const _STICKY_APPROACH_MAX_RISE: int = 48
const _STICKY_ENTRY_RISE: int = 64
const _STICKY_ENTRY_GAP: float = 54.0
const _STICKY_EXIT_MAX_WIDTH: float = 92.0
const _VARIANT_LEFT: float = 24.0
const _VARIANT_RIGHT: float = 616.0
const _MOVING_EDGE_GAP: float = 42.0
const _RHYTHM_EDGE_GAP: float = 32.0
const _SPRING_EXIT_RISE: int = 132
const _SPRING_EXIT_GAP: float = 44.0
const _REVEAL_RISE_LIMIT: int = 46
const _REVEAL_APPROACH_WIDTH: float = 124.0
const _REVEAL_SIDE_GAP: float = 72.0
const _ROCK_SCENE: PackedScene = preload("res://scenes/quests/platformer_rock.tscn")
const _ROCK_MIN_WIDTH: float = 96.0
const _ROCK_MAX_WIDTH: float = 216.0
const _ROCK_SIDE_PADDING: float = 8.0
const _ROCK_START_LEAD: int = 2
const _ROCK_EXIT_GRACE: float = 0.55
const _VOLLEY_SCENE: PackedScene = preload("res://scenes/quests/platformer_arrow_volley.tscn")
const _VOLLEY_SPACING: int = 14
const _VOLLEY_TOP_INSET: float = 48.0
const _FLAME_VENT_SCENE: PackedScene = preload("res://scenes/quests/platformer_flame_vent.tscn")
const _FLAME_SPACING: int = 16
const _FLAME_HEIGHT_ABOVE_TARGET: float = 18.0
const _WALL_HAZARD_ROCK_BUFFER: int = 3

@export_range(1, 600) var duration_seconds: int = 180
## Zero rolls a fresh base layout each run; a nonzero seed repeats it.
@export var course_seed: int = 0
## Zero shuffles the variants anew each run; a nonzero seed repeats their order.
@export var variant_seed: int = 0
@export var falling_rocks_enabled: bool = true
@export var arrow_volleys_enabled: bool = true
@export var flame_vents_enabled: bool = true
@export_range(1.0, 8.0, 0.05) var starting_crumble_interval: float = 3.5
@export_range(1.0, 8.0, 0.05) var minimum_crumble_interval: float = 1.15
@export_range(1, 100) var crumble_ramp_ledges: int = 24
@export var milestone_landmarks: Array[PlatformerLandmarkData] = []

var _highest: int = 0
var _highest_y: float = START.y
var _built_through: int = -1
var _last_exit_position: Vector2 = START
var _last_built_width: float = START_WIDTH
var _last_built_variant: PlatformerLedge.Variant = PlatformerLedge.Variant.STANDARD
var _course_direction: float = 1.0
var _sticky_direction: float = 1.0
var _course_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _variant_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _rock_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _variant_pool: Array[PlatformerLedge.Variant] = []
var _variant_window_start: int = -1
var _variants_in_window: int = 0
var _last_variant: int = -_VARIANT_SPACING
var _next_variant: PlatformerLedge.Variant = PlatformerLedge.Variant.STANDARD
var _next_retirement: int = 0
var _crumble_progress: float = 0.0
var _ledges: Dictionary[int, PlatformerLedge] = {}
var _landmarks: Dictionary[int, PlatformerLandmark] = {}
var _counterweights: Dictionary[int, PlatformerCounterweight] = {}
var _rock_crossings: Dictionary[int, Vector2] = {}
var _next_rock_slot: int = WARMUP_END + _ROCK_START_LEAD + 1
var _rock_approach: int = -1
var _rock_passing: bool = false
var _rock_grace_left: float = 0.0
var _next_volley_slot: int = WARMUP_END + 1
var _volley: PlatformerArrowVolley = null
var _next_flame_slot: int = WARMUP_END + 1
var _flame_approach: int = -1
var _flame_vent: PlatformerFlameVent = null
var _revealed_ledge: PlatformerLedge = null
var _banner_tween: Tween = null
var _ending: bool = false
var _displayed_seconds: int = -1

@onready var _hero: PlatformerHero = $Hero
@onready var _ledges_root: Node2D = $Ledges
@onready var _rocks_root: Node2D = $Rocks
@onready var _volleys_root: Node2D = $Volleys
@onready var _flame_vents_root: Node2D = $FlameVents
@onready var _left_wall: Node2D = $Walls/Left
@onready var _right_wall: Node2D = $Walls/Right
@onready var _camera: Camera2D = $Camera
@onready var _clock: Timer = $Clock
@onready var _time_label: Label = %Time
@onready var _score_label: Label = %Score
@onready var _milestone_plate: PanelContainer = %MilestonePlate
@onready var _milestone_label: Label = %MilestoneLabel
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _end_panel: RunEndPanel = %EndPanel


func _ready() -> void:
	if course_seed == 0:
		_course_rng.randomize()
	else:
		_course_rng.seed = course_seed
	if variant_seed == 0:
		_variant_rng.randomize()
	else:
		_variant_rng.seed = variant_seed
	_rock_rng.seed = _course_rng.seed
	_build_through(LOOKAHEAD)
	_hero.position = START + Vector2.UP
	_hero.ledge_landed.connect(_on_ledge_landed)
	_hero.ledge_departed.connect(_on_ledge_departed)
	_clock.timeout.connect(_end.bind("TIME UP"))
	_pause_menu.resume_requested.connect(_resume)
	_pause_menu.retreat_requested.connect(_end.bind("RETREATED"))
	_end_panel.continue_pressed.connect(_continue)
	_score_label.text = "HIGHEST LEDGE   0"
	_clock.start(float(duration_seconds))
	_update_clock()


func _process(_delta: float) -> void:
	_update_clock()


func _physics_process(delta: float) -> void:
	if _hero.position.y > _highest_y + FALL_DISTANCE:
		_end("FELL INTO THE VOID")
		return
	_rock_grace_left = maxf(0.0, _rock_grace_left - delta)
	_advance_crumble(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not _ending:
		get_viewport().set_input_as_handled()
		get_tree().paused = true
		_pause_menu.open()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false


func show_hero(data: HeroData) -> void:
	_hero.show_hero(data)


func _build_through(last_index: int) -> void:
	if last_index <= _built_through:
		return
	for index: int in range(_built_through + 1, last_index + 1):
		var ledge: PlatformerLedge = LEDGE_SCENE.instantiate()
		ledge.height_index = index
		ledge.variant = _next_variant
		_next_variant = _choose_variant(index + 1)
		ledge.hints_reveal = _next_variant == PlatformerLedge.Variant.REVEAL
		if index == 0:
			ledge.surface_width = START_WIDTH
			ledge.position = START
		else:
			ledge.position = _place_next_ledge(ledge)
			# Consume the usual RNG draws, then apply the authored crossing geometry.
			if ledge.variant == PlatformerLedge.Variant.COUNTERWEIGHT:
				_attach_counterweight(index, _last_exit_position).place_deck(ledge, false)
			elif _counterweights.has(index - 1):
				_counterweights[index - 1].place_deck(ledge, true)
			elif _counterweights.has(index - 2):
				_counterweights[index - 2].place_exit(ledge)
		_last_exit_position = ledge.position + Vector2(ledge.travel, 0.0)
		_last_built_width = ledge.surface_width
		_last_built_variant = ledge.variant
		if ledge.variant == PlatformerLedge.Variant.SINGLE_USE:
			ledge.consumed.connect(_on_ledge_consumed.bind(index))
		_ledges[index] = ledge
		_ledges_root.add_child(ledge)
		if index > 0 and index % MILESTONE_INTERVAL == 0:
			_attach_landmark(ledge, index)
		_schedule_rock(index - 1)
	_built_through = last_index


func _attach_counterweight(index: int, approach: Vector2) -> PlatformerCounterweight:
	var pair: PlatformerCounterweight = PlatformerCounterweight.new()
	pair.position = approach
	pair.facing = 1.0 if approach.x <= (SHAFT_LEFT + SHAFT_RIGHT) * 0.5 else -1.0
	add_child(pair)
	_counterweights[index] = pair
	_hero.ledge_landed.connect(pair.board)
	_hero.ledge_departed.connect(pair.leave)
	return pair


func _place_next_ledge(ledge: PlatformerLedge) -> Vector2:
	var index: int = ledge.height_index
	var milestone_data: PlatformerLandmarkData = (
		_landmark_data_for(index) if index > 0 and index % MILESTONE_INTERVAL == 0 else null
	)
	var beat: int = index % RECOVERY_INTERVAL
	var recovery: bool = index >= TRAVERSE_START and beat == 0
	var precision: float = 0.0
	var traverse: float = 0.0
	var gap_ramp: float = 0.0
	var combination: float = 0.0
	if not recovery:
		precision = smoothstep(WARMUP_END, COMBINATIONS_START, index)
		traverse = smoothstep(TRAVERSE_START, COURSE_RAMP_END, index)
		gap_ramp = smoothstep(GAP_RAMP_START, COURSE_RAMP_END, index)
		if beat >= RECOVERY_INTERVAL - 3:
			combination = smoothstep(COMBINATIONS_START, COURSE_RAMP_END, index)

	var min_width: float = 112.0 if recovery else lerpf(92.0, 32.0, precision) - 4.0 * combination
	var max_width: float = lerpf(140.0, 54.0, precision) - 18.0 * combination
	if beat == RECOVERY_INTERVAL - 2:
		var pinpoint: float = smoothstep(COMBINATIONS_START, PINPOINT_RAMP_END, index)
		var pinpoint_width: float = (
			22.0 if index % (2 * RECOVERY_INTERVAL) >= RECOVERY_INTERVAL else 24.0
		)
		min_width = lerpf(min_width, pinpoint_width, pinpoint)
		max_width = lerpf(max_width, pinpoint_width, pinpoint)
	ledge.surface_width = 2.0 * roundf(_course_rng.randf_range(min_width, max_width) * 0.5)
	if milestone_data != null:
		ledge.surface_width = maxf(ledge.surface_width, milestone_data.platform_width)

	var rise: int = _course_rng.randi_range(
		roundi(lerpf(42.0, 50.0, traverse)), roundi(lerpf(50.0, 60.0, traverse))
	)
	var spacing: float = _course_rng.randf()
	var easy_shift: float = lerpf(32.0, 64.0 if recovery else 82.0, spacing)
	# Budget edge-to-edge clearance, leaving room for the hero's 18 px body.
	var gap_limit: float = 92.0 - 0.75 * (rise - 42.0)
	var hard_gap: float = lerpf(64.0 + 6.0 * combination, gap_limit, spacing)
	var half_widths: float = (_last_built_width + ledge.surface_width) * 0.5
	var shift: int = roundi(lerpf(easy_shift, hard_gap + half_widths, gap_ramp))
	if ledge.variant != PlatformerLedge.Variant.STANDARD:
		ledge.surface_width = maxf(ledge.surface_width, _VARIANT_MIN_WIDTH)
	if ledge.hints_reveal:
		ledge.surface_width = maxf(ledge.surface_width, _REVEAL_APPROACH_WIDTH)
	if _course_rng.randf() < lerpf(0.18, 0.48, traverse):
		_course_direction *= -1.0
	var min_x: float = COURSE_LEFT
	var max_x: float = COURSE_RIGHT
	if milestone_data != null:
		var half_w: float = ledge.surface_width * 0.5
		min_x = maxf(COURSE_LEFT, SHAFT_LEFT + half_w)
		max_x = minf(COURSE_RIGHT, SHAFT_RIGHT - half_w)
	var x: float = _last_exit_position.x + shift * _course_direction
	if x < min_x or x > max_x:
		_course_direction *= -1.0
		x = _last_exit_position.x + shift * _course_direction
	if milestone_data != null:
		x = clampf(x, min_x, max_x)
	if _last_built_variant == PlatformerLedge.Variant.SPRING:
		rise = _SPRING_EXIT_RISE
	if ledge.variant in [PlatformerLedge.Variant.MOVING, PlatformerLedge.Variant.KICKBACK]:
		x = _place_transport(ledge)
	elif ledge.variant == PlatformerLedge.Variant.STICKY:
		ledge.surface_width = _RUNUP_WIDTH
		rise = _STICKY_ENTRY_RISE
		x = _sticky_step_x(ledge.surface_width, _STICKY_ENTRY_GAP)
	elif _last_built_variant == PlatformerLedge.Variant.STICKY:
		ledge.surface_width = minf(ledge.surface_width, _STICKY_EXIT_MAX_WIDTH)
		x = _sticky_step_x(ledge.surface_width, _runup_exit_gap(rise))
	elif _last_built_variant == PlatformerLedge.Variant.REVERSAL:
		x = _place_offset_exit(ledge.surface_width, _runup_exit_gap(rise), Vector2(min_x, max_x))
	elif _last_built_variant == PlatformerLedge.Variant.SPRING:
		x = _place_offset_exit(ledge.surface_width, _SPRING_EXIT_GAP, Vector2(min_x, max_x))
	elif ledge.variant == PlatformerLedge.Variant.REVEAL:
		rise = mini(rise, _REVEAL_RISE_LIMIT)
		x = _place_offset_exit(ledge.surface_width, _REVEAL_SIDE_GAP, Vector2(min_x, max_x))
	else:
		x = _fit_variant_jump(ledge, x, Vector2(min_x, max_x))
	if _next_variant == PlatformerLedge.Variant.STICKY:
		ledge.surface_width = maxf(ledge.surface_width, _STICKY_APPROACH_WIDTH)
		rise = mini(rise, _STICKY_APPROACH_MAX_RISE)
		x = _place_sticky_approach(x, ledge.surface_width)
	elif ledge.variant == PlatformerLedge.Variant.REVERSAL:
		ledge.surface_width = maxf(ledge.surface_width, _RUNUP_WIDTH)
		x = _reserve_exit_room(ledge, x, _runup_exit_gap(42))
	elif ledge.variant == PlatformerLedge.Variant.SPRING:
		ledge.surface_width = minf(ledge.surface_width, _SPRING_MAX_WIDTH)
		x = _reserve_exit_room(ledge, x, _SPRING_EXIT_GAP)
	return Vector2(x, _last_exit_position.y - rise)


func _place_sticky_approach(x: float, width: float) -> float:
	# Reserve the far-side exit before placing the approach, so it never flips back.
	_sticky_direction = 1.0 if _last_exit_position.x <= (SHAFT_LEFT + SHAFT_RIGHT) * 0.5 else -1.0
	var room: float = width * 0.5 + _STICKY_ENTRY_GAP + _RUNUP_WIDTH
	room += _runup_exit_gap(42) + _STICKY_EXIT_MAX_WIDTH
	if _sticky_direction > 0.0:
		return clampf(x, COURSE_LEFT, _VARIANT_RIGHT - room)
	return clampf(x, _VARIANT_LEFT + room, COURSE_RIGHT)


func _sticky_step_x(width: float, gap: float) -> float:
	return _last_exit_position.x + (_last_built_width * 0.5 + width * 0.5 + gap) * _sticky_direction


func _runup_exit_gap(rise: int) -> float:
	return lerpf(76.0, 64.0, inverse_lerp(42.0, 60.0, rise))


func _reserve_exit_room(ledge: PlatformerLedge, x: float, gap: float) -> float:
	var half_width: float = ledge.surface_width * 0.5
	x = clampf(x, _VARIANT_LEFT + half_width, _VARIANT_RIGHT - half_width)
	var index: int = ledge.height_index
	if (index + 1) % MILESTONE_INTERVAL != 0:
		return x
	var landmark: PlatformerLandmarkData = _landmark_data_for(index + 1)
	if landmark == null:
		return x
	# Reserve space for the jump without shifting the landmark out of the shaft.
	var landmark_width: float = maxf(140.0, landmark.platform_width)
	var shift: float = half_width + landmark_width * 0.5 + gap
	var left: float = minf(x, SHAFT_RIGHT - landmark_width * 0.5 - shift)
	var right: float = maxf(x, SHAFT_LEFT + landmark_width * 0.5 + shift)
	return left if x - left <= right - x else right


func _place_offset_exit(width: float, gap: float, bounds: Vector2) -> float:
	var shift: float = (_last_built_width + width) * 0.5 + gap
	return _offset_from_previous(shift, bounds)


func _offset_from_previous(shift: float, bounds: Vector2) -> float:
	var from_x: float = _last_exit_position.x
	var x: float = from_x + shift * _course_direction
	if x < bounds.x or x > bounds.y:
		_course_direction *= -1.0
		x = from_x + shift * _course_direction
	return clampf(x, bounds.x, bounds.y)


func _place_transport(ledge: PlatformerLedge) -> float:
	var half_width: float = ledge.surface_width * 0.5
	var left: float = _VARIANT_LEFT + half_width
	var right: float = _VARIANT_RIGHT - half_width
	var distance: float = PlatformerLedge.TRANSPORT_DISTANCE
	var from_x: float = _last_exit_position.x
	# Pick the closest boarding position that leaves room for a full crossing.
	var left_dock: float = clampf(from_x, left, right - distance)
	var right_dock: float = clampf(from_x, left + distance, right)
	if absf(from_x - left_dock) <= absf(from_x - right_dock):
		ledge.travel = distance
		return left_dock
	ledge.travel = -distance
	return right_dock


func _fit_variant_jump(ledge: PlatformerLedge, x: float, bounds: Vector2) -> float:
	var reach: float = INF
	var half_widths: float = (_last_built_width + ledge.surface_width) * 0.5
	if _last_built_variant in [PlatformerLedge.Variant.MOVING, PlatformerLedge.Variant.KICKBACK]:
		reach = half_widths + _MOVING_EDGE_GAP
	if (ledge.variant == PlatformerLedge.Variant.RHYTHM
			or _last_built_variant == PlatformerLedge.Variant.RHYTHM):
		reach = minf(reach, half_widths + _RHYTHM_EDGE_GAP)
	if is_inf(reach):
		return x
	var from_x: float = _last_exit_position.x
	return clampf(x, maxf(bounds.x, from_x - reach), minf(bounds.y, from_x + reach))


func _choose_variant(index: int) -> PlatformerLedge.Variant:
	# Leave a normal jump out of the crossing before the next variant.
	if index < _FIRST_VARIANT or _is_protected_ledge(index) or _counterweights.has(index - 3):
		return PlatformerLedge.Variant.STANDARD

	var band_start: int = _FIRST_VARIANT
	var quota: int = 2
	if index >= COMBINATIONS_START:
		band_start = COMBINATIONS_START
		quota = 4
	elif index >= TRAVERSE_START:
		band_start = TRAVERSE_START
		quota = 3
	var window_start: int = index - (index - band_start) % _VARIANT_WINDOW
	var window_end: int = window_start + _VARIANT_WINDOW
	if index < TRAVERSE_START:
		window_end = mini(window_end, TRAVERSE_START)
	if _variant_window_start != window_start:
		_variant_window_start = window_start
		_variants_in_window = 0

	var next_slot: int = window_start + floori(
		float(_variants_in_window * (window_end - window_start)) / quota
	)
	if (_variants_in_window >= quota or index < next_slot
			or index - _last_variant < _VARIANT_SPACING):
		return PlatformerLedge.Variant.STANDARD
	if _variant_pool.is_empty():
		for variant: PlatformerLedge.Variant in PlatformerLedge.Variant.values():
			if variant != PlatformerLedge.Variant.STANDARD:
				_variant_pool.append(variant)
	var crossing_fits: bool = (
		(index - 1) % MILESTONE_INTERVAL != 0
		and not _is_protected_ledge(index + 1) and not _is_protected_ledge(index + 2)
	)
	var sticky_fits: bool = not _is_protected_ledge(index - 1) and not _is_protected_ledge(index + 1)
	var eligible: Array[int] = []
	for slot: int in _variant_pool.size():
		var candidate: PlatformerLedge.Variant = _variant_pool[slot]
		if candidate == PlatformerLedge.Variant.COUNTERWEIGHT and not crossing_fits:
			continue
		if candidate == PlatformerLedge.Variant.STICKY and not sticky_fits:
			continue
		eligible.append(slot)
	if eligible.is_empty():
		return PlatformerLedge.Variant.STANDARD
	_variants_in_window += 1
	_last_variant = index
	var slot: int = eligible[_variant_rng.randi_range(0, eligible.size() - 1)]
	var variant: PlatformerLedge.Variant = _variant_pool[slot]
	_variant_pool.remove_at(slot)
	return variant


func _is_protected_ledge(index: int) -> bool:
	var beat: int = index % RECOVERY_INTERVAL
	return (
		index % MILESTONE_INTERVAL == 0
		or (index >= TRAVERSE_START and beat == 0)
		or (index >= COMBINATIONS_START and beat == RECOVERY_INTERVAL - 2)
	)


func _schedule_rock(index: int) -> void:
	if not falling_rocks_enabled or index < _next_rock_slot:
		return
	for neighbor: int in range(index - 1, index + 2):
		var ledge: PlatformerLedge = _ledges.get(neighbor)
		if (ledge == null or ledge.variant != PlatformerLedge.Variant.STANDARD
				or neighbor % MILESTONE_INTERVAL == 0 or ledge.hints_reveal):
			return
		if _counterweights.has(neighbor - 1) or _counterweights.has(neighbor - 2):
			return
		if neighbor >= maxi(index, TRAVERSE_START) and neighbor % RECOVERY_INTERVAL == 0:
			return
	var lower: PlatformerLedge = _ledges[index]
	var upper: PlatformerLedge = _ledges[index + 1]
	var left: float = minf(
		lower.position.x - lower.surface_width * 0.5, upper.position.x - upper.surface_width * 0.5
	)
	var right: float = maxf(
		lower.position.x + lower.surface_width * 0.5, upper.position.x + upper.surface_width * 0.5
	)
	var width: float = maxf(_ROCK_MIN_WIDTH, right - left + _ROCK_SIDE_PADDING * 2.0)
	if width > _ROCK_MAX_WIDTH:
		return
	_rock_crossings[index - 1] = Vector2((left + right) * 0.5, width)
	var minimum_gap: int = 12
	if index >= COMBINATIONS_START:
		minimum_gap = 8
	elif index >= TRAVERSE_START:
		minimum_gap = 10
	_next_rock_slot = index + _rock_rng.randi_range(minimum_gap, minimum_gap + 4)


func _on_ledge_landed(ledge: PlatformerLedge) -> void:
	_show_reveal(ledge)
	if is_instance_valid(_flame_vent) and _flame_vent.ignition_held:
		if ledge.height_index >= _flame_approach:
			_flame_vent.ignition_held = false
			_next_flame_slot = _flame_approach + _FLAME_SPACING
		else:
			_flame_vent.queue_free()
			_flame_vent = null
	if ledge.height_index <= _highest:
		return
	var previous_highest: int = _highest
	_highest = ledge.height_index
	_highest_y = to_local(ledge.global_position).y
	_camera.position.y = _highest_y - CAMERA_LEAD
	_score_label.text = "HIGHEST LEDGE   %d" % _highest
	_build_through(_highest + LOOKAHEAD)
	_ledges[_highest + 1].prepare_boarding()
	_start_rock_crossing(ledge)
	_start_flame_vent(ledge)
	_start_arrow_volley(ledge)
	_reach_milestones(previous_highest)
	# Below the death boundary, a ledge is already unreachable. Don't spend
	# countdown ticks on off-screen ledges while the hero waits above them.
	var screen_bottom: float = (get_canvas_transform().affine_inverse() * get_viewport_rect().end).y
	var discard_below: float = maxf(_highest_y + FALL_DISTANCE, screen_bottom)
	_skip_consumed_ledges()
	while _next_retirement < _highest:
		var oldest: PlatformerLedge = _ledges[_next_retirement]
		if oldest.visual_top_y() <= discard_below:
			break
		_remove_oldest().queue_free()
		_skip_consumed_ledges()


func _on_ledge_departed(ledge: PlatformerLedge, jumped: bool) -> void:
	var target: PlatformerLedge = _ledges.get(ledge.height_index + 1) if jumped else null
	_show_reveal(target)
	if target != null and target.height_index > _highest:
		_start_flame_vent(target, true)


func _start_rock_crossing(ledge: PlatformerLedge) -> void:
	if is_instance_valid(_volley) or is_instance_valid(_flame_vent):
		return
	var approach_index: int = ledge.height_index
	var last_approach: int = approach_index + _ROCK_START_LEAD
	while approach_index <= last_approach and not _rock_crossings.has(approach_index):
		approach_index += 1
	if approach_index > last_approach:
		return
	var lane: Vector2 = _rock_crossings[approach_index]
	var lower: PlatformerLedge = _ledges[approach_index + 1]
	var rock: PlatformerRock = _ROCK_SCENE.instantiate()
	rock.position = _rocks_root.to_local(_ledges_root.to_global(Vector2(lane.x, lower.position.y)))
	rock.span = lane.y
	rock.hero_struck.connect(_hero.shove_off_ledge.bind(lower.horizontal_edges()))
	rock.crossing_cleared.connect(_on_rock_crossing_cleared.bind(approach_index))
	_rock_crossings.erase(approach_index)
	_rock_approach = approach_index
	_rock_grace_left = 0.0
	_rock_passing = true
	_rocks_root.add_child(rock)


func _on_rock_crossing_cleared(approach_index: int) -> void:
	if approach_index == _rock_approach:
		_rock_passing = false
		_rock_grace_left = _ROCK_EXIT_GRACE


func _start_arrow_volley(approach: PlatformerLedge) -> void:
	var index: int = approach.height_index
	if not arrow_volleys_enabled or index < _next_volley_slot:
		return
	var target: PlatformerLedge = _ledges[index + 1]
	if not _can_place_wall_hazard(approach, target):
		return

	var left: float = _volleys_root.to_local(_left_wall.global_position).x
	var right: float = _volleys_root.to_local(_right_wall.global_position).x
	var target_x: float = _volleys_root.to_local(target.global_position).x
	var screen_to_wall: Transform2D = _volleys_root.get_global_transform_with_canvas().affine_inverse()
	var top: Vector2 = get_viewport_rect().position + Vector2(0, _VOLLEY_TOP_INSET)
	var slit_y: float = (screen_to_wall * top).y
	_volley = _VOLLEY_SCENE.instantiate()
	_volley.position = Vector2(left if target_x <= (left + right) * 0.5 else right, slit_y)
	_volley.aim_target = _hero
	_volley.hero_struck.connect(_hero.shove_from_volley)
	_next_volley_slot = index + _VOLLEY_SPACING
	_volleys_root.add_child(_volley)


func _start_flame_vent(approach: PlatformerLedge, hold_ignition: bool = false) -> void:
	var index: int = approach.height_index
	if not flame_vents_enabled or index < _next_flame_slot:
		return
	var target: PlatformerLedge = _ledges[index + 1]
	if not _can_place_wall_hazard(approach, target):
		return
	var left: float = _flame_vents_root.to_local(_left_wall.global_position).x
	var right: float = _flame_vents_root.to_local(_right_wall.global_position).x
	var landing: Vector2 = _flame_vents_root.to_local(target.global_position)
	var from_left: bool = landing.x <= (left + right) * 0.5
	var wall_x: float = left if from_left else right

	_flame_vent = _FLAME_VENT_SCENE.instantiate()
	_flame_vent.position = Vector2(wall_x, landing.y - _FLAME_HEIGHT_ABOVE_TARGET)
	_flame_vent.rotation = 0.0 if from_left else PI
	_flame_vent.reach = right - left
	# An incoming jump can brush the lane above the safe takeoff ledge.
	_flame_vent.ignition_held = hold_ignition
	_flame_vent.hero_struck.connect(_hero.shove_off_ledge.bind(target.horizontal_edges()))
	_flame_approach = index
	if not hold_ignition:
		_next_flame_slot = index + _FLAME_SPACING
	_flame_vents_root.add_child(_flame_vent)


func _can_place_wall_hazard(approach: PlatformerLedge, target: PlatformerLedge) -> bool:
	if is_instance_valid(_volley) or is_instance_valid(_flame_vent):
		return false
	var index: int = approach.height_index
	if _rock_passing or index <= _rock_approach + _WALL_HAZARD_ROCK_BUFFER:
		return false
	for neighbor: int in range(index, index + _WALL_HAZARD_ROCK_BUFFER + 1):
		if _rock_crossings.has(neighbor):
			return false
	for ledge: PlatformerLedge in [approach, target]:
		var neighbor: int = ledge.height_index
		if ledge.variant != PlatformerLedge.Variant.STANDARD or ledge.hints_reveal:
			return false
		if (_is_protected_ledge(neighbor) or _counterweights.has(neighbor - 1)
				or _counterweights.has(neighbor - 2)):
			return false
	return true


func _show_reveal(ledge: PlatformerLedge) -> void:
	if is_instance_valid(_revealed_ledge) and _revealed_ledge != ledge:
		_revealed_ledge.hide()
	_revealed_ledge = null
	if ledge != null and ledge.variant == PlatformerLedge.Variant.REVEAL:
		_revealed_ledge = ledge
		ledge.show()


func _on_ledge_consumed(index: int) -> void:
	_ledges.erase(index)


func _skip_consumed_ledges() -> void:
	while _next_retirement <= _highest and not _ledges.has(_next_retirement):
		_next_retirement += 1


func _landmark_data_for(milestone: int) -> PlatformerLandmarkData:
	if milestone_landmarks.is_empty():
		return null
	for entry: PlatformerLandmarkData in milestone_landmarks:
		if entry != null and entry.milestone_level == milestone:
			return entry
	var slot: int = ((milestone / MILESTONE_INTERVAL) - 1) % milestone_landmarks.size()
	return milestone_landmarks[slot]


func _attach_landmark(ledge: PlatformerLedge, milestone: int) -> void:
	var data: PlatformerLandmarkData = _landmark_data_for(milestone)
	if data == null:
		return
	var landmark: PlatformerLandmark = LANDMARK_SCENE.instantiate()
	landmark.configure(data, milestone)
	ledge.attach_landmark(landmark)
	_landmarks[milestone] = landmark


func _reach_milestones(previous_highest: int) -> void:
	var reached_levels: Array[int] = []
	for milestone: int in _landmarks.keys():
		if milestone > previous_highest and milestone <= _highest:
			reached_levels.append(milestone)
	reached_levels.sort()
	for milestone: int in reached_levels:
		var landmark: PlatformerLandmark = _landmarks[milestone]
		if is_instance_valid(landmark):
			landmark.mark_reached()
			_show_milestone_banner(landmark)


func _show_milestone_banner(landmark: PlatformerLandmark) -> void:
	if landmark.data == null:
		return
	_milestone_label.text = "LEDGE %d - %s" % [
		landmark.milestone_level, landmark.data.display_name.to_upper()
	]
	_milestone_plate.visible = true
	_milestone_plate.modulate.a = 0.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_milestone_plate, "modulate:a", 1.0, BANNER_FADE_IN)
	_banner_tween.tween_interval(BANNER_HOLD)
	_banner_tween.tween_property(_milestone_plate, "modulate:a", 0.0, BANNER_FADE_OUT)
	_banner_tween.tween_callback(_hide_milestone_banner)


func _hide_milestone_banner() -> void:
	_milestone_plate.visible = false


func _advance_crumble(delta: float) -> void:
	var ramp: float = minf(1.0, float(_highest) / crumble_ramp_ledges)
	var interval: float = lerpf(
		starting_crumble_interval, minf(starting_crumble_interval, minimum_crumble_interval), ramp
	)
	_crumble_progress = minf(1.0, _crumble_progress + delta / interval)
	_skip_consumed_ledges()
	if _crumble_progress >= 1.0 and _next_retirement <= _highest:
		if _next_retirement == _rock_approach and (_rock_passing or _rock_grace_left > 0.0):
			return
		if _ledges[_next_retirement].is_first_crossing():
			return
		if _counterweights.has(_next_retirement) and _counterweights[_next_retirement].holds_crumble():
			return
		# Only protect the takeoff ledge, and only through the first clear crossing window.
		if (_next_retirement == _highest and _highest == _flame_approach
				and is_instance_valid(_flame_vent) and _flame_vent.holds_crumble()):
			return
		# Give the player one boarding window even if the ledge is across the shaft.
		if _next_retirement == _highest and _ledges[_highest + 1].is_boarding_pending():
			return
		_crumble_progress = 0.0
		_remove_oldest().retire()


func _remove_oldest() -> PlatformerLedge:
	var ledge: PlatformerLedge = _ledges[_next_retirement]
	if _counterweights.has(_next_retirement):
		_counterweights[_next_retirement].retire()
		_counterweights.erase(_next_retirement)
		_ledges.erase(_next_retirement + 1)
	_ledges.erase(_next_retirement)
	_landmarks.erase(_next_retirement)
	_rock_crossings.erase(_next_retirement)
	_next_retirement += 1
	return ledge


func _update_clock() -> void:
	var seconds: int = ceili(_clock.time_left)
	if seconds != _displayed_seconds:
		_displayed_seconds = seconds
		_time_label.text = RunResult.clock(float(seconds))


func _resume() -> void:
	_pause_menu.close()
	get_tree().paused = false


func _end(title: String) -> void:
	if _ending:
		return
	_ending = true
	if _banner_tween != null:
		_banner_tween.kill()
	_hide_milestone_banner()
	var elapsed: float = float(duration_seconds) - _clock.time_left
	_clock.stop()
	_time_label.text = RunResult.clock(float(duration_seconds - floori(elapsed)))
	get_tree().paused = true
	_pause_menu.close()
	_end_panel.show_climb(title, elapsed, float(duration_seconds), _highest)


func _continue() -> void:
	get_tree().paused = false
	if finished.has_connections():
		finished.emit()
	else:
		var error: Error = get_tree().reload_current_scene()
		if error != OK:
			push_error("PlatformerRun: could not restart the standalone scene: %s." % error)
