class_name PlatformerLedge
extends StaticBody2D
## A one-way ledge that warns before it stops supporting the hero.

const FADE_TIME: float = 0.2
const WARNING_TINT: Color = Color(1.0, 0.65, 0.42)

var height_index: int = 0

@onready var _sprite: Sprite2D = $Sprite
@onready var _collision: CollisionShape2D = $CollisionShape2D


func retire(warning_time: float) -> void:
	var crumble: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	crumble.tween_property(_sprite, "modulate", WARNING_TINT, warning_time * 0.25)
	crumble.tween_property(_sprite, "modulate", Color.WHITE, warning_time * 0.25)
	crumble.tween_property(_sprite, "modulate", WARNING_TINT, warning_time * 0.5)
	crumble.tween_callback(_disable_collision)
	crumble.tween_property(_sprite, "modulate:a", 0.0, FADE_TIME)
	crumble.tween_callback(queue_free)


func _disable_collision() -> void:
	_collision.set_deferred("disabled", true)
