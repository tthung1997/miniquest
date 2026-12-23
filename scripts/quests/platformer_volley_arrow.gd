class_name PlatformerVolleyArrow
extends Area2D
## A straight shot that keeps flying after the wall slit scrolls out of view.

signal hero_struck

const _CULL_MARGIN: float = 16.0
const _INK: Color = Color("#171826")
const _BRASS: Color = Color("#d49c55")
const _GLINT: Color = Color("#fff1b3")

var speed: float = 480.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += transform.x * speed * delta
	var screen_position: Vector2 = get_global_transform_with_canvas().origin
	if not get_viewport_rect().grow(_CULL_MARGIN).has_point(screen_position):
		queue_free()


func _draw() -> void:
	draw_line(Vector2(-12, 0), Vector2(12, 0), _INK, 6.0)
	draw_line(Vector2(-12, 0), Vector2(12, 0), _BRASS, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(5, -3), Vector2(5, 3)]), _GLINT)


func _on_body_entered(body: Node2D) -> void:
	if body is PlatformerHero:
		hero_struck.emit()
