class_name PlatformerFlameVent
extends Area2D
## A wall jet that cycles through warning, fire and clear phases until scrolled past.

signal hero_struck(source_x: float)

const _JET_HALF_HEIGHT: float = 8.0
const _HIT_INTERVAL: float = 0.2
const _ART: Texture2D = preload("res://assets/sprites/platformer/briarwood_flame_vent.svg")
const _NOZZLE_X: float = 39.0
const _EMBER: Color = Color("#ffaf44")
const _HOT: Color = Color("#fff1af")

@export_range(64.0, 640.0, 1.0, "or_greater", "suffix:px") var reach: float = 160.0
@export_range(0.25, 1.0, 0.05, "suffix:s") var warning_seconds: float = 0.35
@export_range(0.2, 1.5, 0.05, "suffix:s") var burst_seconds: float = 1.2
@export_range(0.8, 2.0, 0.05, "suffix:s") var clear_seconds: float = 1.0

var ignition_held: bool = false

var _elapsed: float = 0.0
var _hit_cooldown: float = 0.0
var _first_cycle: bool = true

@onready var _hitbox: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	var shape: RectangleShape2D = _hitbox.shape
	shape.size = Vector2(reach, 2.0 * _JET_HALF_HEIGHT)
	_hitbox.position.x = reach * 0.5


func _physics_process(delta: float) -> void:
	var half_height: float = _ART.get_height() * 0.5
	var bounds: Rect2 = Rect2(0.0, -half_height, reach, half_height * 2.0)
	var screen_bounds: Rect2 = get_global_transform_with_canvas() * bounds
	if screen_bounds.position.y >= get_viewport_rect().end.y:
		queue_free()
		return
	if ignition_held and _elapsed >= warning_seconds:
		return
	var burst_end: float = warning_seconds + burst_seconds
	var was_clear: bool = _elapsed >= burst_end
	_elapsed += delta
	if ignition_held:
		_elapsed = minf(_elapsed, warning_seconds)
	var cycle_end: float = burst_end + clear_seconds
	if _elapsed >= cycle_end:
		_elapsed = fmod(_elapsed, cycle_end)
		_first_cycle = false
	if _is_burning():
		_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
		if _hit_cooldown <= 0.0:
			_strike_overlapping_hero()
	else:
		_hit_cooldown = 0.0
	if _elapsed < burst_end or not was_clear:
		queue_redraw()


func _draw() -> void:
	# The area rotates to face inward; keep the art and rising sparks upright on either wall.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, signf(transform.x.x)))
	var pilot: Color = Color("#985035")
	if _is_burning():
		_draw_flame_layer(Color("#b3322c"), 10.0, 7.0, 0.0)
		_draw_flame_layer(Color("#f06524"), 7.0, 5.0, 1.1)
		_draw_flame_layer(_EMBER, 3.0, 4.0, 2.3)
		_draw_flame_details()
		pilot = _HOT
	elif _elapsed <= warning_seconds:
		var charge: float = _elapsed / warning_seconds
		pilot = _EMBER.lerp(_HOT, charge)
		var warning: Color = Color("#ad6136").lerp(pilot, charge)
		draw_dashed_line(Vector2(_NOZZLE_X, 0), Vector2(reach, 0), warning, 2.0, 7.0)
	draw_texture(_ART, Vector2(0, -_ART.get_height() * 0.5))
	draw_rect(Rect2(_NOZZLE_X, -1, 3, 2), pilot)


func holds_crumble() -> bool:
	return _first_cycle


func _draw_flame_layer(color: Color, height: float, turbulence: float, phase: float) -> void:
	var steps: int = ceili((reach - _NOZZLE_X) / 4.0)
	var outline: PackedVector2Array = PackedVector2Array()
	outline.resize((steps + 1) * 2)
	for step: int in range(steps + 1):
		var x: float = lerpf(_NOZZLE_X, reach, float(step) / steps)
		var swell: float = lerpf(0.25, 1.0, smoothstep(_NOZZLE_X, _NOZZLE_X + 26.0, x))
		var wave: float = (x - _elapsed * 220.0) * 0.12 + phase
		var center: float = 2.0 * sin(wave * 0.47)
		var tongue: float = pow(maxf(0.0, sin(wave + sin(wave * 0.61))), 2.0)
		var underside: float = maxf(0.0, sin(wave * 0.88 + 2.0))
		outline[step] = Vector2(x, roundf(swell * (center - height - turbulence * tongue)))
		outline[outline.size() - 1 - step] = Vector2(
			x, roundf(swell * (center + height + turbulence * 0.6 * underside))
		)
	draw_colored_polygon(outline, color)


func _draw_flame_details() -> void:
	var span: float = reach - _NOZZLE_X
	for index: int in ceili(span / 29.0):
		var x: float = _NOZZLE_X + fposmod(index * 29.0 + _elapsed * 250.0, span)
		var length: float = minf(11.0 + float(index % 4) * 5.0, reach - x)
		if length < 2.0:
			continue
		var y: float = roundf(3.0 * sin(index * 1.7 + _elapsed * 8.0))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, y), Vector2(x + length * 0.4, y - 3),
			Vector2(x + length, y - 2), Vector2(x + length * 0.57, y + 2),
		]), _HOT if index % 3 == 0 else Color("#ffd575"))
		if index % 3 != 0:
			var drift: float = fposmod(_elapsed * 2.8 + index * 0.39, 1.0)
			var ember_y: float = roundf(lerpf(8.0, 22.0, drift))
			if index % 2 == 0:
				ember_y = -ember_y
			var color: Color = _EMBER.lerp(Color("#bd482d", 0.35), drift)
			draw_rect(Rect2(floorf(x), ember_y, minf(3.0, reach - x), 2.0), color)


func _is_burning() -> bool:
	return _elapsed > warning_seconds and _elapsed < warning_seconds + burst_seconds


func _strike_overlapping_hero() -> void:
	for body: Node2D in get_overlapping_bodies():
		if body is PlatformerHero:
			_hit_cooldown = _HIT_INTERVAL
			hero_struck.emit(global_position.x)
			return
