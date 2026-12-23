class_name PlatformerArrowVolley
extends Node2D
## A wall-mounted crossbow that fires aimed rounds until the camera climbs past it.

signal hero_struck(horizontal_direction: float)

const _ARROW_SCENE: PackedScene = preload("res://scenes/quests/platformer_volley_arrow.tscn")
const _CROSSBOW_ART: Texture2D = preload(
	"res://assets/sprites/chibi/equipment/weapon/crossbow_icon.png"
)
const _ROUND_SIZE: int = 3
const _STOCK_PIVOT: Vector2 = Vector2(5, 27)
const _SPRITE_AIM: Vector2 = Vector2(20, -23)
const _BRASS: Color = Color("#d49c55")
const _CHARGED_TINT: Color = Color(1.35, 1.22, 0.9)

@export var aim_target: PlatformerHero
@export_range(0.25, 1.0, 0.05, "suffix:s") var warning_seconds: float = 0.55
@export_range(300.0, 800.0, 10.0, "suffix:px/s") var arrow_speed: float = 480.0
@export_range(0.08, 0.25, 0.01, "suffix:s") var arrow_interval: float = 0.12
@export_range(0.55, 2.0, 0.05, "suffix:s") var round_delay: float = 0.9

var _round: _Round = null
var _shots_left: int = 0
var _time_to_shot: float = 0.0
var _stopped: bool = false


func _ready() -> void:
	_time_to_shot = warning_seconds
	set_physics_process(is_instance_valid(aim_target))


func _physics_process(delta: float) -> void:
	if not _stopped:
		var bounds: Rect2 = Rect2(-_STOCK_PIVOT, _CROSSBOW_ART.get_size())
		var screen_pose: Transform2D = get_global_transform_with_canvas() * _crossbow_pose()
		_stopped = (screen_pose * bounds).position.y >= get_viewport_rect().end.y
		_stopped = _stopped or not is_instance_valid(aim_target)
	if _stopped:
		queue_redraw()
		if get_child_count() == 0:
			queue_free()
		return

	_time_to_shot -= delta
	if _time_to_shot <= 0.0:
		if _shots_left == 0:
			_round = _Round.new()
			_round.direction = _aim_direction()
			_shots_left = _ROUND_SIZE
		var arrow: PlatformerVolleyArrow = _ARROW_SCENE.instantiate()
		arrow.rotation = _round.direction.angle()
		arrow.speed = arrow_speed
		arrow.hero_struck.connect(_on_arrow_struck.bind(_round))
		add_child(arrow)
		_shots_left -= 1
		_time_to_shot += arrow_interval if _shots_left > 0 else round_delay
	queue_redraw()


func _draw() -> void:
	if _stopped:
		return
	var charge: float = 0.0
	if _shots_left == 0 and is_instance_valid(aim_target):
		charge = clampf(1.0 - _time_to_shot / warning_seconds, 0.0, 1.0)
	draw_set_transform_matrix(_crossbow_pose())
	draw_texture(_CROSSBOW_ART, -_STOCK_PIVOT, Color.WHITE.lerp(_CHARGED_TINT, charge))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if charge > 0.0:
		var aim: Vector2 = _aim_direction()
		draw_line(aim * 30.0, aim * lerpf(30.0, 48.0, charge), _BRASS, 2.0)


func _crossbow_pose() -> Transform2D:
	var aim: Vector2 = _aim_direction() if is_instance_valid(aim_target) else Vector2.RIGHT
	if _shots_left > 0:
		aim = _round.direction
	var pose: Transform2D = Transform2D(aim.angle(), Vector2.ZERO)
	if aim.x < 0.0:
		pose.y = -pose.y
	return pose * Transform2D(-_SPRITE_AIM.angle(), Vector2.ZERO)


func _aim_direction() -> Vector2:
	var offset: Vector2 = to_local(aim_target.center())
	return Vector2.RIGHT if offset.is_zero_approx() else offset.normalized()


func _on_arrow_struck(round_shot: _Round) -> void:
	if not round_shot.hit:
		round_shot.hit = true
		hero_struck.emit(round_shot.direction.x)


class _Round:
	var direction: Vector2 = Vector2.RIGHT
	var hit: bool = false
