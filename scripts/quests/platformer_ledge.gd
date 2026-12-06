class_name PlatformerLedge
extends StaticBody2D
## A one-way ledge that warns before it stops supporting the hero.

const FADE_TIME: float = 0.2
const WARNING_TIME: float = 0.6
const WARNING_TINT: Color = Color(1.0, 0.65, 0.42)

var height_index: int = 0
var surface_width: float = 92.0

@onready var _art: NinePatchRect = $Art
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


func retire() -> void:
	var crumble: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	crumble.tween_property(_art, "modulate", WARNING_TINT, WARNING_TIME * 0.25)
	crumble.tween_property(_art, "modulate", Color.WHITE, WARNING_TIME * 0.25)
	crumble.tween_property(_art, "modulate", WARNING_TINT, WARNING_TIME * 0.5)
	crumble.tween_callback(_disable_collision)
	crumble.tween_property(_art, "modulate:a", 0.0, FADE_TIME)
	crumble.tween_callback(queue_free)


func _disable_collision() -> void:
	_collision.set_deferred("disabled", true)
