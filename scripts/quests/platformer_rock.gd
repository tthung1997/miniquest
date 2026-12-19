class_name PlatformerRock
extends Area2D
## Falls through a crossing from well above the camera and continues out of view.

signal hero_struck(boulder_x: float)
signal crossing_cleared

const _ART: Texture2D = preload("res://assets/sprites/platformer/briarwood_boulder.svg")
const _HULL_SIZE: Vector2 = Vector2(96.0, 60.0)
const _MIN_DROP: float = 360.0
const _ENTRY_MARGIN: float = 24.0

@export_range(96.0, 216.0, 1.0, "suffix:px") var span: float = 112.0
@export_range(100.0, 400.0, 5.0, "suffix:px/s") var fall_speed: float = 215.0

var _half_height: float = 0.0
var _ground_y: float = 0.0
var _cleared: bool = false

@onready var _outline: ConvexPolygonShape2D = $CollisionShape2D.shape


func _ready() -> void:
	_ground_y = position.y
	var height: float = maxf(60.0, span * 0.59)
	_half_height = height * 0.5
	var hull_scale: Vector2 = Vector2(span, height) / _HULL_SIZE
	var points: PackedVector2Array = _outline.points
	for index: int in points.size():
		points[index] *= hull_scale
	_outline.points = points
	var camera_top: float = get_global_transform_with_canvas().affine_inverse().origin.y
	position.y = _ground_y - maxf(_ENTRY_MARGIN - camera_top, _MIN_DROP) - _half_height
	body_entered.connect(_on_body_entered)
	monitoring = true


func _physics_process(delta: float) -> void:
	position.y += fall_speed * delta
	var screen_top: Vector2 = get_global_transform_with_canvas() * Vector2(0, -_half_height)
	var offscreen: bool = screen_top.y >= get_viewport_rect().end.y
	if not _cleared and (position.y - _half_height >= _ground_y or offscreen):
		_cleared = true
		crossing_cleared.emit()
	if offscreen:
		queue_free()


func _draw() -> void:
	draw_texture_rect(_ART, Rect2(-span * 0.5, -_half_height, span, _half_height * 2.0), false)


func _on_body_entered(body: Node2D) -> void:
	if body is PlatformerHero:
		hero_struck.emit(global_position.x)
