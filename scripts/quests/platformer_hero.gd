class_name PlatformerHero
extends CharacterBody2D
## Side-view movement, with airborne poses applied to the dressed doll only.

signal ledge_landed(ledge: PlatformerLedge)
signal ledge_departed(ledge: PlatformerLedge, jumped: bool)

enum _Pose {
	GROUNDED,
	RISE,
	APEX,
	FALL,
}

const COYOTE_TIME: float = 0.1
const JUMP_BUFFER: float = 0.12
const JUMP_CUT: float = 0.45
const FALL_GRAVITY_MULTIPLIER: float = 1.35
const STICKY_SPEED_MULTIPLIER: float = 0.30
const STICKY_TRACTION_MULTIPLIER: float = 1.6

const RISE_FRAME: int = 1
const APEX_SPEED: float = 95.0
const MIN_LAND_SPEED: float = 80.0
const HEAVY_LAND_SPEED: float = 460.0
const TAKEOFF_SCALE: Vector2 = Vector2(0.96, 1.05)
const RISE_SCALE: Vector2 = Vector2(0.98, 1.03)
const LAND_SCALE: Vector2 = Vector2(1.05, 0.94)
const TAKEOFF_SETTLE_TIME: float = 0.09
const APEX_SETTLE_TIME: float = 0.07
const LAND_RECOVER_TIME: float = 0.095
const LAND_BRACE_TIME: float = 0.05
const LAND_BRACE_MAX_VX: float = 24.0
const DUST_LIGHT: Color = Color(0.76, 0.82, 0.80)
const DUST_MOSS: Color = Color(0.62, 0.72, 0.46)
const DUST_ALPHA_STEPS: float = 3.0
const DUST_PEAK_ALPHA: float = 0.85
const _SHOVE_EDGE_CLEARANCE: float = 28.0
const _SHOVE_MIN_DISTANCE: float = 32.0
const _ARROW_SHOVE_SPEED: float = 350.0
const _ARROW_SHOVE_SECONDS: float = 0.16

@export var move_speed: float = 198.0
@export var acceleration: float = 3000.0
@export var jump_speed: float = 440.0
@export var gravity: float = 1240.0
@export_range(0.08, 0.3, 0.01, "suffix:s") var rock_shove_seconds: float = 0.16

var _jump_buffer: float = 0.0
var _coyote: float = 0.0
var _pose: _Pose = _Pose.GROUNDED
var _pose_tween: Tween = null
var _land_brace_timer: float = 0.0
var _dust: Array[_DustPuff] = []
var _ground_ledge: PlatformerLedge = null
var _reversal_in_air: bool = false
var _spring_pending: bool = false
var _spring_rising: bool = false
var _shove_velocity: float = 0.0
var _shove_left: float = 0.0

@onready var _doll: PaperDoll = $PaperDoll
@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	var write_index: int = 0
	for read_index: int in _dust.size():
		var puff: _DustPuff = _dust[read_index]
		puff.age += delta
		if puff.age >= puff.lifetime:
			continue
		puff.world_position += puff.velocity * delta
		puff.velocity.x *= maxf(0.0, 1.0 - 6.0 * delta)
		_dust[write_index] = puff
		write_index += 1
	_dust.resize(write_index)
	queue_redraw()
	if _dust.is_empty():
		set_process(false)


func _physics_process(delta: float) -> void:
	var was_grounded: bool = is_on_floor()
	var previous_ledge: PlatformerLedge = null
	if was_grounded and is_instance_valid(_ground_ledge):
		previous_ledge = _ground_ledge
	var reversed: bool = _reversal_in_air
	if was_grounded:
		reversed = (
			previous_ledge != null and previous_ledge.variant == PlatformerLedge.Variant.REVERSAL
		)
	var direction: float = Input.get_axis(&"move_left", &"move_right")
	if reversed:
		direction = -direction
	_coyote = COYOTE_TIME if was_grounded else maxf(0.0, _coyote - delta)
	_jump_buffer = (
		JUMP_BUFFER if Input.is_action_just_pressed(&"jump") else maxf(0.0, _jump_buffer - delta)
	)

	var jumped: bool = false
	if _spring_pending or (_jump_buffer > 0.0 and _coyote > 0.0):
		velocity.y = -PlatformerLedge.SPRING_SPEED if _spring_pending else -jump_speed
		_spring_rising = _spring_pending
		_spring_pending = false
		_jump_buffer = 0.0
		_coyote = 0.0
		jumped = true
	elif not was_grounded:
		var multiplier: float = FALL_GRAVITY_MULTIPLIER if velocity.y >= 0.0 else 1.0
		velocity.y += gravity * multiplier * delta
	if velocity.y < 0.0 and not _spring_rising and not Input.is_action_pressed(&"jump"):
		# Cut once; releasing before a buffered jump produces a short hop too.
		velocity.y = maxf(velocity.y, -jump_speed * JUMP_CUT)

	var speed: float = move_speed
	var traction: float = acceleration
	if (
		not jumped and previous_ledge != null
		and previous_ledge.variant == PlatformerLedge.Variant.STICKY
	):
		speed *= STICKY_SPEED_MULTIPLIER
		traction *= STICKY_TRACTION_MULTIPLIER
	var pre_position: Vector2 = global_position
	var pre_fall_speed: float = maxf(0.0, velocity.y)
	var shoving: bool = _shove_left > 0.0
	if shoving:
		velocity.x = _shove_velocity * minf(_shove_left / delta, 1.0)
		_shove_left = maxf(0.0, _shove_left - delta)
	else:
		velocity.x = move_toward(velocity.x, direction * speed, traction * delta)
	move_and_slide()
	if shoving and (_shove_left <= 0.0 or is_on_wall()):
		_shove_left = 0.0
		velocity.x = 0.0
	_reversal_in_air = reversed and not is_on_floor()
	if velocity.y >= 0.0:
		_spring_rising = false
	_update_doll(direction, was_grounded, jumped, pre_position, pre_fall_speed, delta)
	_ground_ledge = _find_ground_ledge(previous_ledge)
	if previous_ledge != null and _ground_ledge != previous_ledge:
		ledge_departed.emit(previous_ledge, jumped)
	if _ground_ledge != null and _ground_ledge != previous_ledge:
		_spring_pending = _ground_ledge.variant == PlatformerLedge.Variant.SPRING
		_ground_ledge.landed_on()
		ledge_landed.emit(_ground_ledge)


func _draw() -> void:
	for puff: _DustPuff in _dust:
		var remaining: float = 1.0 - puff.age / puff.lifetime
		var stepped: float = ceilf(remaining * DUST_ALPHA_STEPS) / DUST_ALPHA_STEPS
		var color: Color = puff.color
		color.a = stepped * DUST_PEAK_ALPHA
		var local: Vector2 = to_local(puff.world_position)
		var snapped: Vector2 = Vector2(floorf(local.x), floorf(local.y))
		draw_rect(Rect2(snapped, Vector2(puff.size, puff.size)), color)


func show_hero(data: HeroData) -> void:
	_doll.wear_armour(data.armour)
	_doll.wear_boots(data.boots)
	_doll.wield(data.weapon)


func center() -> Vector2:
	return _collision.global_position


func shove_off_ledge(boulder_x: float, landing_edges: Vector2) -> void:
	if is_on_floor() and is_instance_valid(_ground_ledge):
		var half_width: float = _ground_ledge.surface_width * 0.5
		var center_x: float = _ground_ledge.global_position.x
		landing_edges = Vector2(center_x - half_width, center_x + half_width)
	var away: float = signf(global_position.x - boulder_x)
	if is_zero_approx(away):
		var midpoint: float = (landing_edges.x + landing_edges.y) * 0.5
		away = -1.0 if global_position.x <= midpoint else 1.0
	var edge: float = landing_edges.x if away < 0.0 else landing_edges.y
	var clear_x: float = edge + away * _SHOVE_EDGE_CLEARANCE
	var distance: float = maxf(_SHOVE_MIN_DISTANCE, away * (clear_x - global_position.x))
	_shove(away * distance / rock_shove_seconds, rock_shove_seconds)


func shove_from_volley(horizontal_direction: float) -> void:
	_shove(horizontal_direction * _ARROW_SHOVE_SPEED, _ARROW_SHOVE_SECONDS)


func _shove(speed: float, duration: float) -> void:
	_shove_velocity = speed
	_shove_left = duration
	_doll.hurt()


func _find_ground_ledge(previous_ledge: PlatformerLedge) -> PlatformerLedge:
	if not is_on_floor():
		return null
	for index: int in get_slide_collision_count():
		var collision: KinematicCollision2D = get_slide_collision(index)
		if collision.get_normal().dot(up_direction) > 0.9:
			var body: Object = collision.get_collider()
			if body is PlatformerLedge:
				return body
			return null
	return previous_ledge


func _update_doll(
	direction: float,
	was_grounded: bool,
	jumped: bool,
	pre_position: Vector2,
	pre_fall_speed: float,
	delta: float,
) -> void:
	if not is_zero_approx(direction):
		var should_face_right: bool = direction > 0.0
		if should_face_right != _doll.is_facing_right():
			_doll.set_facing_right(should_face_right)

	_doll.rotation = 0.0

	if is_on_floor():
		if not was_grounded:
			_pose = _Pose.GROUNDED
			if pre_fall_speed >= MIN_LAND_SPEED:
				var weight: float = clampf(
					(pre_fall_speed - MIN_LAND_SPEED) / (HEAVY_LAND_SPEED - MIN_LAND_SPEED),
					0.0,
					1.0,
				)
				_doll.scale = Vector2.ONE.lerp(LAND_SCALE, 0.45 + 0.55 * weight)
				_tween_doll_scale(Vector2.ONE, LAND_RECOVER_TIME)
				_spawn_landing_dust(weight)
				if absf(velocity.x) <= LAND_BRACE_MAX_VX:
					_land_brace_timer = LAND_BRACE_TIME
			else:
				_tween_doll_scale(Vector2.ONE, APEX_SETTLE_TIME)
		elif _pose != _Pose.GROUNDED:
			_pose = _Pose.GROUNDED
			_tween_doll_scale(Vector2.ONE, APEX_SETTLE_TIME)

		if absf(velocity.x) > LAND_BRACE_MAX_VX:
			_land_brace_timer = 0.0
		else:
			_land_brace_timer = maxf(0.0, _land_brace_timer - delta)
		var moving: bool = absf(velocity.x) > 1.0 and _land_brace_timer <= 0.0
		_doll.play(PaperDoll.WALK_CLIP if moving else PaperDoll.IDLE_CLIP)
		return

	_land_brace_timer = 0.0
	if jumped:
		_pose = _Pose.RISE
		_doll.pose(PaperDoll.WALK_CLIP, RISE_FRAME)
		_doll.scale = TAKEOFF_SCALE
		_tween_doll_scale(RISE_SCALE, TAKEOFF_SETTLE_TIME)
		_spawn_takeoff_dust(pre_position)
		return

	if velocity.y < -APEX_SPEED:
		if _pose != _Pose.RISE:
			_pose = _Pose.RISE
			_doll.pose(PaperDoll.WALK_CLIP, RISE_FRAME)
			_tween_doll_scale(RISE_SCALE, TAKEOFF_SETTLE_TIME)
	elif velocity.y <= APEX_SPEED and (_pose == _Pose.RISE or _pose == _Pose.APEX):
		if _pose != _Pose.APEX:
			_pose = _Pose.APEX
			_doll.pose(PaperDoll.WALK_CLIP, RISE_FRAME)
			_tween_doll_scale(Vector2.ONE, APEX_SETTLE_TIME)
	elif _pose != _Pose.FALL:
		_pose = _Pose.FALL
		_doll.pose(PaperDoll.IDLE_CLIP, 0)
		_tween_doll_scale(Vector2.ONE, APEX_SETTLE_TIME)


func _tween_doll_scale(target: Vector2, duration: float) -> void:
	if _pose_tween != null:
		_pose_tween.kill()
	_pose_tween = create_tween()
	_pose_tween.tween_property(_doll, "scale", target, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _spawn_takeoff_dust(origin: Vector2) -> void:
	_add_dust(origin, Vector2(-5.0, -2.0), Vector2(-16.0, -10.0), 2.0, 0.17, DUST_LIGHT)
	_add_dust(origin, Vector2(0.0, -1.0), Vector2(0.0, -6.0), 1.0, 0.14, DUST_MOSS)
	_add_dust(origin, Vector2(4.0, -2.0), Vector2(16.0, -10.0), 2.0, 0.17, DUST_LIGHT)


func _spawn_landing_dust(weight: float) -> void:
	var spread: float = 24.0 + 16.0 * weight
	var inner: float = 14.0 + 10.0 * weight
	var outer_life: float = 0.19 + 0.05 * weight
	var inner_size: float = 2.0 if weight >= 0.45 else 1.0
	_add_dust(
		global_position, Vector2(-13.0, -2.0), Vector2(-spread, -8.0), 2.0, outer_life, DUST_LIGHT
	)
	_add_dust(
		global_position, Vector2(11.0, -2.0), Vector2(spread, -8.0), 2.0, outer_life, DUST_LIGHT
	)
	_add_dust(
		global_position, Vector2(-10.0, -4.0), Vector2(-inner, -15.0), inner_size, 0.17, DUST_MOSS
	)
	_add_dust(
		global_position, Vector2(9.0, -4.0), Vector2(inner, -15.0), inner_size, 0.17, DUST_MOSS
	)


func _add_dust(
	origin: Vector2,
	offset: Vector2,
	vel: Vector2,
	size: float,
	lifetime: float,
	color: Color,
) -> void:
	var puff: _DustPuff = _DustPuff.new()
	puff.world_position = origin + offset
	puff.velocity = vel
	puff.size = size
	puff.lifetime = lifetime
	puff.color = color
	_dust.append(puff)
	set_process(true)
	queue_redraw()


class _DustPuff:
	var world_position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var lifetime: float = 0.16
	var size: float = 2.0
	var color: Color = Color.WHITE
