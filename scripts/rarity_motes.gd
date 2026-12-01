class_name RarityMotes
extends Node2D
## Subtle rising pixel-art motes behind a PaperDoll for pulsing rarity tiers
## (Epic and Legendary).
##
## Drawn in local doll-pixel coordinates with integer snapping, so motes stay
## crisp at both 1x in the arena and 2x in menus without warm-up gaps. Stays
## idle (process disabled) whenever no pulsing rarity is active.

## Horizontal anchor offsets flanking the hero's silhouette, in doll pixels.
## Kept outside the torso/arms so motes frame the hero cleanly without hiding
## behind the body or obscuring gear colours.
const LANES: Array[float] = [-16.0, 15.0, -19.0, 18.0, -14.0, 17.0, -18.0, 13.0]
const START_Y: Array[float] = [-5.0, -9.0, -7.0, -11.0, -14.0, -6.0, -12.0, -16.0]
const RISE_HEIGHT: Array[float] = [34.0, 36.0, 32.0, 34.0, 32.0, 35.0, 30.0, 32.0]
const SPEEDS: Array[float] = [0.24, 0.28, 0.22, 0.30, 0.26, 0.32, 0.25, 0.29]
const PHASES: Array[float] = [0.12, 0.38, 0.62, 0.84, 0.25, 0.51, 0.74, 0.45]

const BASE_MOTE_COUNT: int = 5
const MAX_MOTE_COUNT: int = 8
## Glow strength at or above which motes expand to the full count and flare
## into crisp 3x3 cross glints at peak brightness (Legendary).
const SPARKLE_THRESHOLD: float = 0.65
const ALPHA_STEPS: float = 4.0
const PEAK_ALPHA: float = 0.95
const SWAY_RADIUS: float = 1.6
const HOT_TINT: Color = Color(1.0, 0.98, 0.90)

var _rarity: RarityData = null
var _seconds: float = 0.0
var _mote_count: int = 0
var _sparkles: bool = false


func _init() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_seconds += delta
	queue_redraw()


func _draw() -> void:
	if _rarity == null or _mote_count <= 0:
		return
	var base_color: Color = _rarity.color
	var pulse_ratio: float = (
		_rarity.glow_at(_seconds) / _rarity.glow_strength
		if _rarity.glow_strength > 0.0 else 1.0
	)
	for i: int in _mote_count:
		var life: float = fposmod(_seconds * SPEEDS[i] + PHASES[i], 1.0)
		var env: float = sin(life * PI)
		if env <= 0.08:
			continue
		var stepped: float = ceilf(env * ALPHA_STEPS) / ALPHA_STEPS
		var alpha: float = stepped * PEAK_ALPHA * pulse_ratio
		var sway: float = sin(life * TAU + float(i) * 1.7) * SWAY_RADIUS
		var px: float = floorf(LANES[i] + sway)
		var py: float = floorf(START_Y[i] - life * RISE_HEIGHT[i])

		if _sparkles and i % 3 == 0 and env > 0.55:
			var core: Color = base_color.lerp(HOT_TINT, 0.82)
			core.a = alpha
			var arm: Color = base_color
			arm.a = alpha * 0.78
			draw_rect(Rect2(Vector2(px, py), Vector2.ONE), core)
			draw_rect(Rect2(Vector2(px - 1.0, py), Vector2.ONE), arm)
			draw_rect(Rect2(Vector2(px + 1.0, py), Vector2.ONE), arm)
			draw_rect(Rect2(Vector2(px, py - 1.0), Vector2.ONE), arm)
			draw_rect(Rect2(Vector2(px, py + 1.0), Vector2.ONE), arm)
		else:
			var core: Color = base_color.lerp(HOT_TINT, 0.65 if env > 0.55 else 0.35)
			core.a = alpha
			draw_rect(Rect2(Vector2(px, py), Vector2.ONE), core)
			if env > 0.35:
				var tail: Color = base_color
				tail.a = alpha * 0.55
				draw_rect(Rect2(Vector2(px, py + 1.0), Vector2.ONE), tail)


## Show rising motes for `rarity` when it pulses, or hide and stop processing.
func set_rarity(rarity: RarityData) -> void:
	_rarity = rarity
	var active: bool = rarity != null and rarity.glow_strength > 0.0 and rarity.glow_pulse
	if active:
		_sparkles = rarity.glow_strength >= SPARKLE_THRESHOLD
		_mote_count = MAX_MOTE_COUNT if _sparkles else BASE_MOTE_COUNT
	else:
		_sparkles = false
		_mote_count = 0
	visible = active
	set_process(active)
	if active:
		queue_redraw()
