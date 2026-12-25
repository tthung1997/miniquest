class_name PlatformerLedge
extends AnimatableBody2D
## A one-way ledge with an optional traversal mechanic.

signal consumed

enum Variant {
	STANDARD,
	STICKY,
	SINGLE_USE,
	REVERSAL,
	MOVING,
	SPRING,
	KICKBACK,
	RHYTHM,
	REVEAL,
	COUNTERWEIGHT,
}

const FADE_TIME: float = 0.2
const WARNING_TIME: float = 0.6
const WARNING_TINT: Color = Color(1.0, 0.65, 0.42)
const TRANSPORT_DISTANCE: float = 320.0
const SPRING_SPEED: float = 640.0

const _BADGES: Array[Texture2D] = [
	null,
	preload("res://assets/sprites/platformer/ledge_sticky.svg"),
	preload("res://assets/sprites/platformer/ledge_single_use.svg"),
	preload("res://assets/sprites/platformer/ledge_reversal.svg"),
	preload("res://assets/sprites/platformer/ledge_moving.svg"),
	preload("res://assets/sprites/platformer/ledge_spring.svg"),
	preload("res://assets/sprites/platformer/ledge_kickback.svg"),
	preload("res://assets/sprites/platformer/ledge_rhythm.svg"),
	null,
	null,
]
const _REVEAL_HINT: Texture2D = preload("res://assets/sprites/platformer/ledge_reveal.svg")
const _MOVE_TIME: float = 2.2
const _KICK_TIME: float = 1.45
const _DOCK_TIME: float = 0.9
const _RHYTHM_PERIOD: float = 2.4
const _RHYTHM_SOLID_TIME: float = 1.65
const _RHYTHM_INK: Color = Color("#d0b1f1")

var height_index: int = 0
var surface_width: float = 92.0
var landmark: PlatformerLandmark = null
var variant: Variant = Variant.STANDARD
var travel: float = 0.0
var hints_reveal: bool = false
var face_badge: Texture2D

var _origin_x: float = 0.0
var _elapsed: float = 0.0
var _boarding_time_left: float = 0.0
var _crossing_time_left: float = 0.0
var _transport_started: bool = false
var _solid: bool = true
var _retiring: bool = false

@onready var _art: NinePatchRect = $Art
@onready var _badge: Sprite2D = $Art/Badge
@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	var shape: RectangleShape2D = _collision.shape
	shape.size.x = surface_width
	# The original art's walkable top begins two pixels in from each edge.
	var art_width: float = surface_width + 4.0
	if art_width < _art.patch_margin_left + _art.patch_margin_right:
		var margin: int = floori(art_width * 0.5) - 1
		_art.patch_margin_left = margin
		_art.patch_margin_right = margin
	_art.size.x = art_width
	_art.position.x = -_art.size.x * 0.5
	if face_badge != null:
		_badge.texture = face_badge
	else:
		_badge.texture = _REVEAL_HINT if hints_reveal else _BADGES[variant]
	_badge.position.x = art_width * 0.5
	_badge.flip_h = variant == Variant.KICKBACK and travel < 0.0
	_origin_x = position.x
	visible = variant != Variant.REVEAL
	sync_to_physics = sync_to_physics or variant == Variant.MOVING or variant == Variant.KICKBACK
	set_physics_process(variant == Variant.MOVING or variant == Variant.RHYTHM)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	match variant:
		Variant.MOVING:
			var leg_time: float = _MOVE_TIME + _DOCK_TIME
			_boarding_time_left = maxf(0.0, _boarding_time_left - delta)
			_crossing_time_left = maxf(0.0, _crossing_time_left - delta)
			_elapsed = fposmod(_elapsed, 2.0 * leg_time)
			var returning: bool = _elapsed >= leg_time
			var leg_elapsed: float = _elapsed - leg_time if returning else _elapsed
			var distance: float = smoothstep(0.0, _MOVE_TIME, leg_elapsed)
			position.x = _origin_x + travel * (1.0 - distance if returning else distance)
		Variant.KICKBACK:
			position.x = _origin_x + travel * smoothstep(0.0, _KICK_TIME, _elapsed)
			_crossing_time_left = maxf(0.0, _crossing_time_left - delta)
			if _crossing_time_left <= 0.0:
				set_physics_process(false)
		Variant.RHYTHM:
			_elapsed = fposmod(_elapsed, _RHYTHM_PERIOD)
			var solid_now: bool = _elapsed < _RHYTHM_SOLID_TIME
			if solid_now != _solid:
				_solid = solid_now
				_collision.set_deferred(&"disabled", not _solid)
				_art.modulate.a = 1.0 if _solid else 0.2
			queue_redraw()


func _draw() -> void:
	if _retiring or variant != Variant.RHYTHM:
		return
	var left: float = -surface_width * 0.5
	if not _solid:
		draw_rect(Rect2(left, 0.0, surface_width, 2.0), _RHYTHM_INK, false, 1.0)
	var duration: float = _RHYTHM_SOLID_TIME if _solid else _RHYTHM_PERIOD - _RHYTHM_SOLID_TIME
	var progress: float = time_until_phase_change() / duration
	draw_rect(Rect2(left, 19.0, surface_width * progress, 2.0), _RHYTHM_INK)


func attach_landmark(node: PlatformerLandmark) -> void:
	landmark = node
	add_child(node)


func horizontal_edges() -> Vector2:
	var half_width: float = surface_width * 0.5
	return Vector2(global_position.x - half_width, global_position.x + half_width)


func landed_on() -> void:
	if _retiring:
		return
	if variant == Variant.SINGLE_USE:
		retire()
		consumed.emit()
	elif variant == Variant.MOVING and not _transport_started:
		_transport_started = true
		var leg_time: float = _MOVE_TIME + _DOCK_TIME
		_crossing_time_left = fposmod(leg_time - _elapsed, 2.0 * leg_time)
	elif variant == Variant.KICKBACK and not _transport_started:
		_transport_started = true
		_crossing_time_left = _KICK_TIME + _DOCK_TIME
		set_physics_process(true)


func is_first_crossing() -> bool:
	return _crossing_time_left > 0.0


func prepare_boarding() -> void:
	if variant == Variant.MOVING and not _transport_started:
		var leg_time: float = _MOVE_TIME + _DOCK_TIME
		_boarding_time_left = 2.0 * leg_time - _elapsed


func is_boarding_pending() -> bool:
	return _boarding_time_left > 0.0 and not _transport_started


func dock_position(landing_side: bool) -> float:
	return _origin_x if landing_side else _origin_x + travel


func time_until_phase_change() -> float:
	return (_RHYTHM_SOLID_TIME if _solid else _RHYTHM_PERIOD) - _elapsed


func visual_top_y() -> float:
	if landmark != null and is_instance_valid(landmark):
		return position.y - landmark.visual_height()
	return position.y


func retire() -> void:
	if _retiring:
		return
	_retiring = true
	set_physics_process(false)
	queue_redraw()
	var crumble: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var warning: Color = WARNING_TINT if _solid else Color(WARNING_TINT, 0.2)
	var neutral: Color = Color.WHITE if _solid else Color(Color.WHITE, 0.2)
	crumble.tween_property(_art, "modulate", warning, WARNING_TIME * 0.25)
	crumble.tween_property(_art, "modulate", neutral, WARNING_TIME * 0.25)
	crumble.tween_property(_art, "modulate", warning, WARNING_TIME * 0.5)
	crumble.tween_callback(_disable_collision)
	crumble.tween_property(_art, "modulate:a", 0.0, FADE_TIME)
	if landmark != null and is_instance_valid(landmark):
		crumble.parallel().tween_property(landmark, "modulate:a", 0.0, FADE_TIME)
	crumble.tween_callback(queue_free)


func _disable_collision() -> void:
	_collision.set_deferred("disabled", true)
