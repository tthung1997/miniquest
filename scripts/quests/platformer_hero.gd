class_name PlatformerHero
extends CharacterBody2D
## Side-view movement, with airborne poses applied to the dressed doll only.

signal ledge_landed(ledge: PlatformerLedge)

const COYOTE_TIME: float = 0.1
const JUMP_BUFFER: float = 0.12
const JUMP_CUT: float = 0.45
const FALL_GRAVITY_MULTIPLIER: float = 1.35

@export var move_speed: float = 198.0
@export var acceleration: float = 3000.0
@export var jump_speed: float = 440.0
@export var gravity: float = 1240.0

var _jump_buffer: float = 0.0
var _coyote: float = 0.0
var _pose: StringName = &""
var _pose_tween: Tween = null

@onready var _doll: PaperDoll = $PaperDoll


func _physics_process(delta: float) -> void:
	var was_grounded: bool = is_on_floor()
	var direction: float = Input.get_axis(&"move_left", &"move_right")
	velocity.x = move_toward(velocity.x, direction * move_speed, acceleration * delta)
	_coyote = COYOTE_TIME if was_grounded else maxf(0.0, _coyote - delta)
	_jump_buffer = (
		JUMP_BUFFER if Input.is_action_just_pressed(&"jump") else maxf(0.0, _jump_buffer - delta)
	)

	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = -jump_speed
		_jump_buffer = 0.0
		_coyote = 0.0
	elif not was_grounded:
		var multiplier: float = FALL_GRAVITY_MULTIPLIER if velocity.y >= 0.0 else 1.0
		velocity.y += gravity * multiplier * delta
	if velocity.y < 0.0 and not Input.is_action_pressed(&"jump"):
		# Cut once; releasing before a buffered jump produces a short hop too.
		velocity.y = maxf(velocity.y, -jump_speed * JUMP_CUT)

	move_and_slide()
	_update_doll(direction, was_grounded)
	if is_on_floor() and not was_grounded:
		for index: int in get_slide_collision_count():
			var collision: KinematicCollision2D = get_slide_collision(index)
			var ledge: Object = collision.get_collider()
			if ledge is PlatformerLedge and collision.get_normal().dot(up_direction) > 0.9:
				ledge_landed.emit(ledge)
				break


func show_hero(data: HeroData) -> void:
	_doll.wear_armour(data.armour)
	_doll.wear_boots(data.boots)
	_doll.wield(data.weapon)


func _update_doll(direction: float, was_grounded: bool) -> void:
	var turned: bool = not is_zero_approx(direction) and (direction > 0.0) != _doll.is_facing_right()
	if turned:
		_doll.set_facing_right(direction > 0.0)

	if is_on_floor():
		_doll.play(PaperDoll.WALK_CLIP if absf(velocity.x) > 1.0 else PaperDoll.IDLE_CLIP)
		if _pose != &"grounded":
			_set_pose(&"grounded", Vector2.ONE, 0.0, 0.12)
			if not was_grounded:
				_doll.scale = Vector2(1.1, 0.87)
				_doll.rotation = 0.0
		return

	var rising: bool = velocity.y < 0.0
	var pose: StringName = &"rise" if rising else &"fall"
	if _pose != pose or turned:
		var facing: float = 1.0 if _doll.is_facing_right() else -1.0
		_doll.pose(PaperDoll.WALK_CLIP, 1 if rising else 2)
		_set_pose(pose, Vector2(0.93, 1.07), facing * (-0.12 if rising else 0.12), 0.09)


func _set_pose(pose: StringName, scale_target: Vector2, tilt: float, duration: float) -> void:
	_pose = pose
	if _pose_tween != null:
		_pose_tween.kill()
	_pose_tween = create_tween().set_parallel()
	_pose_tween.tween_property(_doll, "scale", scale_target, duration)
	_pose_tween.tween_property(_doll, "rotation", tilt, duration)
