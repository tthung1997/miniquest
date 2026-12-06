class_name PlatformerRun
extends Node2D
## A timed climb scored by the highest ledge landed on; the run saves nothing.

signal finished

const LEDGE_SCENE: PackedScene = preload("res://scenes/quests/platformer_ledge.tscn")
const START: Vector2 = Vector2(124, 200)
const LEDGE_WIDTHS: Array[int] = [52, 68, 92, 112, 140]
const LEDGE_RISES: Array[int] = [42, 46, 52, 58, 60]
# A full jump from rest can travel about 95 px by the time it descends 60 px.
const LEDGE_SHIFTS: Array[int] = [28, 48, 72, 86, 104]
const COURSE_LEFT: float = 90.0
const COURSE_RIGHT: float = 550.0
const CAMERA_LEAD: float = 20.0
const LOOKAHEAD: int = 5
const FALL_DISTANCE: float = 168.0

@export_range(1, 600) var duration_seconds: int = 180
@export var course_seed: int = 4826
@export_range(1.0, 8.0, 0.05) var starting_crumble_interval: float = 3.5
@export_range(1.0, 8.0, 0.05) var minimum_crumble_interval: float = 1.15
@export_range(1, 100) var crumble_ramp_ledges: int = 24

var _highest: int = 0
var _highest_y: float = START.y
var _built_through: int = -1
var _last_built_position: Vector2 = START
var _course_direction: float = 1.0
var _course_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_retirement: int = 0
var _crumble_progress: float = 0.0
var _ledges: Dictionary[int, PlatformerLedge] = {}
var _ending: bool = false
var _displayed_seconds: int = -1

@onready var _hero: PlatformerHero = $Hero
@onready var _ledges_root: Node2D = $Ledges
@onready var _camera: Camera2D = $Camera
@onready var _clock: Timer = $Clock
@onready var _time_label: Label = %Time
@onready var _score_label: Label = %Score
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
			ledge.surface_width = 140.0
		else:
			_last_built_position = _next_ledge_position()
			ledge.surface_width = LEDGE_WIDTHS[_course_rng.randi_range(0, LEDGE_WIDTHS.size() - 1)]
		ledge.position = _last_built_position
		ledge.height_index = index
		_ledges[index] = ledge
		_ledges_root.add_child(ledge)
	_built_through = last_index


func _next_ledge_position() -> Vector2:
	var rise: int = LEDGE_RISES[_course_rng.randi_range(0, LEDGE_RISES.size() - 1)]
	var shift: int = LEDGE_SHIFTS[_course_rng.randi_range(0, LEDGE_SHIFTS.size() - 1)]
	if _course_rng.randf() < 0.22:
		_course_direction *= -1.0
	var x: float = _last_built_position.x + shift * _course_direction
	if x < COURSE_LEFT or x > COURSE_RIGHT:
		_course_direction *= -1.0
		x = _last_built_position.x + shift * _course_direction
	return Vector2(x, _last_built_position.y - rise)


func _on_ledge_landed(ledge: PlatformerLedge) -> void:
	if ledge.height_index <= _highest:
		return
	_highest = ledge.height_index
	_highest_y = ledge.position.y
	_camera.position.y = _highest_y - CAMERA_LEAD
	_score_label.text = "HIGHEST LEDGE   %d" % _highest
	_build_through(_highest + LOOKAHEAD)
	# Below the death boundary, a ledge is already unreachable. Don't spend
	# countdown ticks on off-screen ledges while the hero waits above them.
	var screen_bottom: float = (get_canvas_transform().affine_inverse() * get_viewport_rect().end).y
	var discard_below: float = maxf(_highest_y + FALL_DISTANCE, screen_bottom)
	while _next_retirement < _highest:
		var oldest: PlatformerLedge = _ledges[_next_retirement]
		if oldest.position.y <= discard_below:
			break
		_remove_oldest().queue_free()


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
