class_name PlatformerCounterweight
extends Node2D
## The two linked decks of the authored crossing.

const _BADGE: Texture2D = preload("res://assets/sprites/platformer/ledge_counterweight.svg")
const _NEAR_HOME: Vector2 = Vector2(112.0, -50.0)
const _FAR_HOME: Vector2 = Vector2(216.0, -54.0)
const _EXIT_OFFSET: Vector2 = Vector2(257.0, -150.0)
const _NEAR_TRAVEL: float = 33.0
const _FAR_TRAVEL: float = -29.0
const _TRAVEL_TIME: float = 0.55
const _RESET_DELAY: float = 0.7
const _FIRST_CROSSING_GRACE: float = 3.2

var facing: float = 1.0

var _near: PlatformerLedge
var _far: PlatformerLedge
var _rider: PlatformerLedge
var _progress: float = 0.0
var _reset_left: float = 0.0
var _crossing_left: float = 0.0
var _crossing_started: bool = false

func _ready() -> void:
	process_physics_priority = -1


func _physics_process(delta: float) -> void:
	_crossing_left = maxf(0.0, _crossing_left - delta)
	if _far == null:
		return
	if _rider == null and _reset_left > 0.0:
		_reset_left -= delta
		return
	var target: float = 1.0 if _rider == _near else 0.0
	var next: float = move_toward(_progress, target, delta / _TRAVEL_TIME)
	if next == _progress:
		return
	_progress = next
	_near.position.y = position.y + _NEAR_HOME.y + _NEAR_TRAVEL * _progress
	_far.position.y = position.y + _FAR_HOME.y + _FAR_TRAVEL * _progress


func place_deck(ledge: PlatformerLedge, far: bool) -> void:
	ledge.sync_to_physics = true
	ledge.face_badge = _BADGE
	if far:
		_far = ledge
		ledge.position = position + _faced(_FAR_HOME)
		ledge.surface_width = 56.0
	else:
		_near = ledge
		ledge.position = position + _faced(_NEAR_HOME)
		ledge.surface_width = 64.0


func place_exit(ledge: PlatformerLedge) -> void:
	ledge.position = position + _faced(_EXIT_OFFSET)
	ledge.surface_width = 72.0


func board(ledge: PlatformerLedge) -> void:
	if ledge == _near or ledge == _far:
		_rider = ledge
		if not _crossing_started:
			_crossing_started = true
			_crossing_left = _FIRST_CROSSING_GRACE


func leave(ledge: PlatformerLedge, _jumped: bool) -> void:
	if ledge == _rider:
		_rider = null
		_reset_left = _RESET_DELAY


func holds_crumble() -> bool:
	return _crossing_left > 0.0


func retire() -> void:
	set_physics_process(false)
	_near.retire()
	_far.retire()
	queue_free()


func _faced(point: Vector2) -> Vector2:
	return Vector2(point.x * facing, point.y)
