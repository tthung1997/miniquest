class_name PlatformerRun
extends Node2D
## A timed climb scored by the highest ledge landed on; the run saves nothing.

signal finished

const LEDGE_SCENE: PackedScene = preload("res://scenes/quests/platformer_ledge.tscn")
const LEDGE_X: Array[float] = [124.0, 224.0, 330.0, 440.0, 528.0, 424.0, 322.0, 208.0]
const LEDGE_RISE: float = 48.0
const START_Y: float = 200.0
const CAMERA_LEAD: float = 20.0
const LOOKAHEAD: int = 5
const SAFE_LEDGES_BELOW: int = 2
const FALL_DISTANCE: float = LEDGE_RISE * float(SAFE_LEDGES_BELOW + 1) + 24.0

@export_range(1, 600) var duration_seconds: int = 180
@export_range(0.1, 2.0, 0.05) var first_warning_seconds: float = 0.75
@export_range(0.1, 2.0, 0.05) var minimum_warning_seconds: float = 0.25
@export_range(1, 100) var warning_ramp_ledges: int = 24

var _highest: int = 0
var _built_through: int = -1
var _next_retirement: int = 0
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
	_build_through(LOOKAHEAD)
	_hero.position = _ledge_position(0) + Vector2.UP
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


func _physics_process(_delta: float) -> void:
	if _hero.position.y > _ledge_position(_highest).y + FALL_DISTANCE:
		_end("FELL INTO THE VOID")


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


func _ledge_position(index: int) -> Vector2:
	return Vector2(LEDGE_X[index % LEDGE_X.size()], START_Y - LEDGE_RISE * index)


func _build_through(last_index: int) -> void:
	for index: int in range(_built_through + 1, last_index + 1):
		var ledge: PlatformerLedge = LEDGE_SCENE.instantiate()
		ledge.position = _ledge_position(index)
		ledge.height_index = index
		_ledges[index] = ledge
		_ledges_root.add_child(ledge)
	_built_through = last_index


func _on_ledge_landed(ledge: PlatformerLedge) -> void:
	if ledge.height_index <= _highest:
		return
	_highest = ledge.height_index
	_camera.position.y = ledge.position.y - CAMERA_LEAD
	_score_label.text = "HIGHEST LEDGE   %d" % _highest
	_build_through(_highest + LOOKAHEAD)
	if _next_retirement >= _highest - SAFE_LEDGES_BELOW:
		return
	var ramp: float = minf(1.0, float(_highest - SAFE_LEDGES_BELOW - 1) / warning_ramp_ledges)
	var warning: float = lerpf(first_warning_seconds, minimum_warning_seconds, ramp)
	while _next_retirement < _highest - SAFE_LEDGES_BELOW:
		_ledges[_next_retirement].retire(warning)
		_ledges.erase(_next_retirement)
		_next_retirement += 1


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
