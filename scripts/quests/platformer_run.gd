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

@export_range(1, 600) var duration_seconds: int = 180
@export var course_seed: int = 4826
@export_range(1.0, 8.0, 0.05) var starting_crumble_interval: float = 3.5
@export_range(1.0, 8.0, 0.05) var minimum_crumble_interval: float = 1.15
@export_range(1, 100) var crumble_ramp_ledges: int = 24
@export var milestone_landmarks: Array[PlatformerLandmarkData] = []

var _highest: int = 0
var _highest_y: float = START.y
var _built_through: int = -1
var _last_built_position: Vector2 = START
var _last_built_width: float = START_WIDTH
var _course_direction: float = 1.0
var _course_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_retirement: int = 0
var _crumble_progress: float = 0.0
var _ledges: Dictionary[int, PlatformerLedge] = {}
var _landmarks: Dictionary[int, PlatformerLandmark] = {}
var _banner_tween: Tween = null
var _ending: bool = false
var _displayed_seconds: int = -1

@onready var _hero: PlatformerHero = $Hero
@onready var _ledges_root: Node2D = $Ledges
@onready var _camera: Camera2D = $Camera
@onready var _clock: Timer = $Clock
@onready var _time_label: Label = %Time
@onready var _score_label: Label = %Score
@onready var _milestone_plate: PanelContainer = %MilestonePlate
@onready var _milestone_label: Label = %MilestoneLabel
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _end_panel: RunEndPanel = %EndPanel


func _ready() -> void:
	_course_rng.seed = course_seed
	_build_through(LOOKAHEAD)
	_hero.position = START + Vector2.UP
	_hero.ledge_landed.connect(_on_ledge_landed)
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
	for index: int in range(_built_through + 1, last_index + 1):
		var ledge: PlatformerLedge = LEDGE_SCENE.instantiate()
		if index == 0:
			ledge.surface_width = START_WIDTH
		else:
			_place_next_ledge(ledge, index)
		ledge.position = _last_built_position
		ledge.height_index = index
		_last_built_width = ledge.surface_width
		_ledges[index] = ledge
		_ledges_root.add_child(ledge)
		if index > 0 and index % MILESTONE_INTERVAL == 0:
			_attach_landmark(ledge, index)
	_built_through = last_index


func _place_next_ledge(ledge: PlatformerLedge, index: int) -> void:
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
	if _course_rng.randf() < lerpf(0.18, 0.48, traverse):
		_course_direction *= -1.0
	var min_x: float = COURSE_LEFT
	var max_x: float = COURSE_RIGHT
	if milestone_data != null:
		var half_w: float = ledge.surface_width * 0.5
		min_x = maxf(COURSE_LEFT, SHAFT_LEFT + half_w)
		max_x = minf(COURSE_RIGHT, SHAFT_RIGHT - half_w)
	var x: float = _last_built_position.x + shift * _course_direction
	if x < min_x or x > max_x:
		_course_direction *= -1.0
		x = _last_built_position.x + shift * _course_direction
	if milestone_data != null:
		x = clampf(x, min_x, max_x)
	_last_built_position = Vector2(x, _last_built_position.y - rise)


func _on_ledge_landed(ledge: PlatformerLedge) -> void:
	if ledge.height_index <= _highest:
		return
	var previous_highest: int = _highest
	_highest = ledge.height_index
	_highest_y = ledge.position.y
	_camera.position.y = _highest_y - CAMERA_LEAD
	_score_label.text = "HIGHEST LEDGE   %d" % _highest
	_build_through(_highest + LOOKAHEAD)
	_reach_milestones(previous_highest)
	# Below the death boundary, a ledge is already unreachable. Don't spend
	# countdown ticks on off-screen ledges while the hero waits above them.
	var screen_bottom: float = (get_canvas_transform().affine_inverse() * get_viewport_rect().end).y
	var discard_below: float = maxf(_highest_y + FALL_DISTANCE, screen_bottom)
	while _next_retirement < _highest:
		var oldest: PlatformerLedge = _ledges[_next_retirement]
		if oldest.visual_top_y() <= discard_below:
			break
		_remove_oldest().queue_free()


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
	if _crumble_progress >= 1.0 and _next_retirement <= _highest:
		_crumble_progress = 0.0
		_remove_oldest().retire()


func _remove_oldest() -> PlatformerLedge:
	var ledge: PlatformerLedge = _ledges[_next_retirement]
	_ledges.erase(_next_retirement)
	_landmarks.erase(_next_retirement)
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
