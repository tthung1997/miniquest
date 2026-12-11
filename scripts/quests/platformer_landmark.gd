class_name PlatformerLandmark
extends Node2D
## A signature Briarwood structure marking a vertical milestone in the climb.

const BASE_EMBED: float = 2.0
const IDLE_MODULATE: Color = Color(0.84, 0.86, 0.92, 0.96)
const REACHED_MODULATE: Color = Color(1.0, 0.99, 0.97, 1.0)
const FLASH_MODULATE: Color = Color(1.16, 1.12, 1.04, 1.0)
const PLAQUE_IDLE_MODULATE: Color = Color(0.92, 0.92, 0.96, 0.96)
const PLAQUE_Y: float = 5.0
const FLASH_TIME: float = 0.14
const SETTLE_TIME: float = 0.35
const MOTE_COUNT: int = 12
const MOTE_ALPHA_STEPS: float = 3.0
const MOTE_PEAK_ALPHA: float = 0.9
const MOTE_LIGHT: Color = Color(1.0, 0.95, 0.82)

var milestone_level: int = 0
var data: PlatformerLandmarkData = null
var reached: bool = false

var _art_width: float = 0.0
var _art_height: float = 0.0
var _motes: Array[_MilestoneMote] = []

@onready var _art: Sprite2D = $Art
@onready var _plaque: PanelContainer = $Plaque
@onready var _plaque_label: Label = %PlaqueLabel


func _ready() -> void:
	set_process(false)
	_art.modulate = IDLE_MODULATE
	_plaque.modulate = PLAQUE_IDLE_MODULATE
	if data != null:
		_apply_data()


func _process(delta: float) -> void:
	var write_index: int = 0
	for read_index: int in _motes.size():
		var mote: _MilestoneMote = _motes[read_index]
		mote.age += delta
		if mote.age >= mote.lifetime:
			continue
		mote.position += mote.velocity * delta
		_motes[write_index] = mote
		write_index += 1
	_motes.resize(write_index)
	queue_redraw()
	if _motes.is_empty():
		set_process(false)


func _draw() -> void:
	for mote: _MilestoneMote in _motes:
		var remaining: float = 1.0 - mote.age / mote.lifetime
		var stepped: float = ceilf(remaining * MOTE_ALPHA_STEPS) / MOTE_ALPHA_STEPS
		var color: Color = mote.color
		color.a = stepped * MOTE_PEAK_ALPHA
		var snapped: Vector2 = Vector2(floorf(mote.position.x), floorf(mote.position.y))
		draw_rect(Rect2(snapped, Vector2(mote.size, mote.size)), color)


func configure(landmark_data: PlatformerLandmarkData, level: int) -> void:
	data = landmark_data
	milestone_level = level
	if is_node_ready():
		_apply_data()


func visual_height() -> float:
	return _art_height


func mark_reached() -> void:
	if reached:
		return
	reached = true
	var glow: Tween = create_tween()
	glow.tween_property(_art, "modulate", FLASH_MODULATE, FLASH_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	glow.tween_property(_art, "modulate", REACHED_MODULATE, SETTLE_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var plaque_glow: Tween = create_tween()
	plaque_glow.tween_property(_plaque, "modulate", Color.WHITE, FLASH_TIME)
	_spawn_motes()


func _apply_data() -> void:
	if data == null:
		return
	if data.texture != null:
		_art.texture = data.texture
		var size: Vector2 = data.texture.get_size()
		_art_width = size.x
		_art_height = maxf(0.0, size.y - BASE_EMBED)
		_art.position = Vector2(-size.x * 0.5, -_art_height)
	else:
		push_warning("PlatformerLandmark '%s' has no texture." % data.id)
	_plaque_label.text = "%d" % milestone_level
	_plaque.reset_size()
	var plaque_size: Vector2 = _plaque.get_combined_minimum_size()
	_plaque.position = Vector2(-roundf(plaque_size.x * 0.5), PLAQUE_Y)


func _spawn_motes() -> void:
	var accent: Color = data.accent_color if data != null else MOTE_LIGHT
	var span_x: float = maxf(64.0, _art_width * 0.72)
	var span_y: float = maxf(64.0, _art_height * 0.75)
	for index: int in MOTE_COUNT:
		var frac: float = (float(index) + 0.5) / float(MOTE_COUNT)
		var mote: _MilestoneMote = _MilestoneMote.new()
		var x: float = (frac - 0.5) * span_x
		var y: float = -16.0 - float((index * 37) % 100) * 0.01 * span_y
		mote.position = Vector2(x, y)
		var drift_x: float = ((float((index * 23) % 11) - 5.0) * 2.2)
		var rise_y: float = -22.0 - float((index * 19) % 7) * 4.0
		mote.velocity = Vector2(drift_x, rise_y)
		mote.lifetime = 0.65 + float(index % 4) * 0.14
		mote.size = 2.0 if index % 3 == 0 else 1.0
		mote.color = accent if index % 2 == 0 else MOTE_LIGHT
		_motes.append(mote)
	set_process(true)
	queue_redraw()


class _MilestoneMote:
	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var lifetime: float = 0.8
	var size: float = 2.0
	var color: Color = Color.WHITE
