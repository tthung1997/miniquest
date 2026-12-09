class_name Enemy
extends CharacterBody2D
## An enemy that chases its target and hurts it on contact.
##
## What kind of enemy it is comes entirely from its EnemyData, so one scene
## serves every enemy. The art is drawn facing right and mirrored to face left.
## Spawners set `data` before adding it to the tree, and `target` whenever they
## like. Shots aim at its middle and its feet are its position, so distances
## measured to an enemy are measured to where it stands.

## Its health ran out. Emitted once, before the body fades away.
signal died(enemy: Enemy)

enum ChargePhase { CHASE, WINDUP, DASH }

## From the feet to the middle of the body.
const BODY_CENTER: Vector2 = Vector2(0.0, -12.0)
## Closer than this to the target it stops, rather than shuddering on top of it.
const STOP_DISTANCE: float = 2.0
const HIT_FLASH: Color = Color(3.0, 3.0, 3.0)
const HIT_FLASH_TIME: float = 0.08
const DEATH_FLASH: Color = Color(2.4, 2.1, 1.7)
const DEATH_FLASH_TIME: float = 0.07
const DEATH_DISSOLVE_TIME: float = 0.28
const ELITE_DISSOLVE_TIME: float = 0.42
const DEATH_PUFF_HOLD: float = 0.40
const DEATH_SQUASH: Vector2 = Vector2(1.14, 0.86)
const DEATH_SETTLE_SCALE: Vector2 = Vector2(0.94, 0.92)
## Subtle warm highlight paired with the ember outline shader during windup.
const WINDUP_TINT: Color = Color(1.08, 0.96, 0.88)
const CHARGE_OUTLINE_SHADER: Shader = preload("res://shaders/charge_outline.gdshader")
const DEATH_DISSOLVE_SHADER: Shader = preload("res://shaders/enemy_death_dissolve.gdshader")
const DEATH_PUFF_SCENE: PackedScene = preload("res://scenes/effects/enemy_death_puff.tscn")
const KNOCKBACK_TIME: float = 0.1
const ELITE_KNOCKBACK_SCALE: float = 0.35
const FLYING_SHADOW_OFFSET_Y: float = 4.0
const FLYING_SHADOW_ALPHA: float = 0.65

@export var data: EnemyData

## Multipliers on the template's health and contact damage, set by a spawner
## before the enemy is added to the tree.
var health_scale: float = 1.0
var damage_scale: float = 1.0

## Who it chases and hurts. Nothing is chased while it is null.
var target: Hero = null
var health: Health = null

var _contact_cooldown: float = 0.0
var _slow_amount: float = 0.0
var _slow_left: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _knockback_left: float = 0.0
var _flash: Tween = null
var _charge_phase: ChargePhase = ChargePhase.CHASE
var _charge_time_left: float = 0.0
var _charge_direction: Vector2 = Vector2.ZERO
var _charge_material: ShaderMaterial = null

@onready var _shadow: Sprite2D = $Shadow
@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _body: CollisionShape2D = $Collision
@onready var _contact: Area2D = $ContactArea


func _ready() -> void:
	if data == null:
		push_error("Enemy '%s' has no EnemyData." % name)
		set_physics_process(false)
		return
	if (data.frames == null or not data.frames.has_animation(&"walk")
			or data.frames.get_frame_count(&"walk") == 0):
		push_error("Enemy '%s' has no walk animation." % name)
		set_physics_process(false)
		return
	var first_frame: Texture2D = data.frames.get_frame_texture(&"walk", 0)
	if first_frame == null:
		push_error("Enemy '%s' has no walk texture." % name)
		set_physics_process(false)
		return
	health = Health.new(data.max_health * health_scale)
	health.died.connect(_on_health_died)
	_sprite.sprite_frames = data.frames
	_sprite.position.y = -first_frame.get_height() * 0.5
	_sprite.play(&"walk")
	_configure_shadow(first_frame)
	if data.charge_speed > 0.0:
		_charge_material = ShaderMaterial.new()
		_charge_material.shader = CHARGE_OUTLINE_SHADER
	_charge_time_left = data.charge_cooldown
	if not is_equal_approx(data.body_scale, 1.0):
		_body.scale = Vector2.ONE * data.body_scale
		_contact.scale = Vector2.ONE * data.body_scale


func _physics_process(delta: float) -> void:
	_contact_cooldown = maxf(_contact_cooldown - delta, 0.0)
	_slow_left = maxf(_slow_left - delta, 0.0)
	if is_zero_approx(_slow_left):
		_slow_amount = 0.0
	var has_target: bool = is_instance_valid(target)
	var to_target: Vector2 = Vector2.ZERO
	if has_target:
		to_target = target.global_position - global_position
		var direction: Vector2 = Vector2.ZERO
		if to_target.length_squared() > STOP_DISTANCE * STOP_DISTANCE:
			direction = to_target.normalized()
		velocity = _chase_or_charge(direction, delta) * (1.0 - _slow_amount)
	else:
		if _charge_phase != ChargePhase.CHASE:
			_finish_charge()
		velocity = Vector2.ZERO

	var recoiling: bool = _knockback_left > 0.0
	if recoiling:
		var push: Vector2 = _knockback_velocity * minf(_knockback_left / delta, 1.0)
		_knockback_left = maxf(_knockback_left - delta, 0.0)
		# Shoves don't stop the charge or change its committed direction.
		velocity = push if _charge_phase == ChargePhase.CHASE else velocity + push
	elif not has_target:
		return

	move_and_slide()
	var facing_x: float = velocity.x
	if recoiling or _charge_phase == ChargePhase.WINDUP:
		facing_x = to_target.x
	if absf(facing_x) > 0.1:
		_sprite.flip_h = facing_x < 0.0
	if has_target:
		_hit_touching_target()


## Where shots should aim, in global space.
func center() -> Vector2:
	var scale_factor: float = data.body_scale if data != null else 1.0
	return global_position + BODY_CENTER * scale_factor


func is_dead() -> bool:
	return health != null and health.is_dead()


func take_damage(amount: float) -> void:
	if health == null or health.is_dead():
		return
	health.take_damage(amount)
	if not health.is_dead():
		_flash_white()


## Briefly recoil along the unit vector `direction`, respecting arena collisions.
func knock_back(direction: Vector2, distance: float) -> void:
	if is_dead() or distance <= 0.0:
		return
	var distance_scale: float = ELITE_KNOCKBACK_SCALE if data.is_elite else 1.0
	_knockback_velocity = direction * (distance * distance_scale / KNOCKBACK_TIME)
	_knockback_left = KNOCKBACK_TIME


## Move at `1 - amount` of normal speed for `seconds`. A stronger or longer
## slow replaces a weaker one.
func slow(amount: float, seconds: float) -> void:
	_slow_amount = clampf(maxf(amount, _slow_amount), 0.0, 0.95)
	_slow_left = maxf(seconds, _slow_left)


func _chase_or_charge(direction: Vector2, delta: float) -> Vector2:
	if data.charge_speed <= 0.0:
		return direction * data.speed

	_charge_time_left = maxf(_charge_time_left - delta, 0.0)
	match _charge_phase:
		ChargePhase.CHASE:
			if _charge_time_left == 0.0 and _can_charge(direction):
				_charge_phase = ChargePhase.WINDUP
				_charge_time_left = data.charge_windup
				_sprite.pause()
				_sprite.self_modulate = WINDUP_TINT
				_set_charge_outline(true)
				return Vector2.ZERO
		ChargePhase.WINDUP:
			if not _can_charge(direction):
				_finish_charge()
			elif _charge_time_left > 0.0:
				return Vector2.ZERO
			else:
				_clear_windup()
				# Aim at launch, then commit so a sidestep can dodge the rush.
				_charge_direction = direction
				_charge_phase = ChargePhase.DASH
				_charge_time_left = data.charge_duration
				return _charge_direction * data.charge_speed
		ChargePhase.DASH:
			if _charge_time_left > 0.0:
				return _charge_direction * data.charge_speed
			_finish_charge()
	return direction * data.speed


func _can_charge(direction: Vector2) -> bool:
	return direction != Vector2.ZERO and target.is_targetable() and not target.is_dead()


func _finish_charge() -> void:
	if _charge_phase == ChargePhase.WINDUP:
		_clear_windup()
	_set_charge_outline(false)
	_charge_phase = ChargePhase.CHASE
	_charge_time_left = data.charge_cooldown


func _clear_windup() -> void:
	_sprite.self_modulate = Color.WHITE
	_sprite.play(&"walk")


func _set_charge_outline(enabled: bool) -> void:
	_sprite.material = _charge_material if enabled else null


func _configure_shadow(first_frame: Texture2D) -> void:
	if _shadow == null:
		return
	var frame_width: float = float(first_frame.get_width())
	var scale_x: float = maxf(frame_width / 32.0, 1.0)
	_shadow.scale = Vector2(scale_x, scale_x * 0.9)
	if data.id == &"blue_bat":
		_shadow.position.y = FLYING_SHADOW_OFFSET_Y
		_shadow.modulate.a = FLYING_SHADOW_ALPHA


func _hit_touching_target() -> void:
	if _contact_cooldown > 0.0:
		return
	for body: Node2D in _contact.get_overlapping_bodies():
		if body is Hero:
			var hero: Hero = body
			# A hero nobody can target is walked through, not hurt.
			if not hero.is_targetable():
				return
			hero.take_damage(data.contact_damage * damage_scale, self)
			_contact_cooldown = data.contact_interval
			return


func _flash_white() -> void:
	if _flash != null:
		_flash.kill()
	_sprite.modulate = HIT_FLASH
	_flash = create_tween()
	_flash.tween_property(_sprite, "modulate", Color.WHITE, HIT_FLASH_TIME)


func _on_health_died() -> void:
	set_physics_process(false)
	velocity = Vector2.ZERO
	if _charge_phase != ChargePhase.CHASE:
		_finish_charge()
	# Out of reach of every shot and scan from here on, while it dissolves.
	set_deferred(&"collision_layer", 0)
	_contact.set_deferred(&"monitoring", false)
	died.emit(self)

	if _flash != null:
		_flash.kill()
	_sprite.pause()
	_spawn_death_puff()

	var dissolve_material: ShaderMaterial = ShaderMaterial.new()
	dissolve_material.shader = DEATH_DISSOLVE_SHADER
	dissolve_material.set_shader_parameter(&"progress", 0.0)
	_sprite.material = dissolve_material
	_sprite.modulate = DEATH_FLASH
	_sprite.scale = DEATH_SQUASH

	var dissolve_time: float = ELITE_DISSOLVE_TIME if data.is_elite else DEATH_DISSOLVE_TIME
	var dissolve_delay: float = DEATH_FLASH_TIME * 0.5
	var hold_tail: float = maxf(DEATH_PUFF_HOLD - (dissolve_delay + dissolve_time), 0.0)
	var death_tween: Tween = create_tween()
	death_tween.set_parallel(true)
	death_tween.tween_property(_sprite, "modulate", Color.WHITE, DEATH_FLASH_TIME)
	death_tween.tween_property(_sprite, "scale", DEATH_SETTLE_SCALE, DEATH_FLASH_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	death_tween.tween_method(
		func(value: float) -> void:
			dissolve_material.set_shader_parameter(&"progress", value),
		0.0,
		1.0,
		dissolve_time,
	).set_delay(dissolve_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _shadow != null:
		death_tween.tween_property(
			_shadow, "modulate", Color(1.0, 1.0, 1.0, 0.0), dissolve_time
		).set_delay(dissolve_delay)
		death_tween.tween_property(
			_shadow, "scale", _shadow.scale * 0.4, dissolve_time
		).set_delay(dissolve_delay)
	death_tween.set_parallel(false)
	if hold_tail > 0.0:
		death_tween.tween_interval(hold_tail)
	death_tween.tween_callback(queue_free)


func _spawn_death_puff() -> void:
	var puff: Node = DEATH_PUFF_SCENE.instantiate()
	if puff is not Node2D:
		push_error("Enemy: enemy_death_puff scene is not a Node2D.")
		puff.free()
		return
	var node: Node2D = puff
	var scale_factor: float = data.body_scale if data != null else 1.0
	node.position = Vector2(0.0, _sprite.position.y * 0.65)
	var puff_scale: float = maxf(scale_factor, 1.0)
	if data != null and data.is_elite:
		puff_scale = maxf(puff_scale, 1.65)
	node.scale = Vector2.ONE * puff_scale
	add_child(node)
