## One-shot tool: draws the Briarwood Ink & Brass skill effect sheets under
## assets/sprites/effects/skills/.
## Run with:
##   & $env:GODOT --headless --path . --script res://tools/build_skill_effects.gd
## Each sheet is a row of square frames. Every effect uses crisp layered pixel art
## (white-hot core -> vivid highlight -> rich midtone -> deep shadow -> 1px #181425
## ink-plum rim on impactful silhouettes) with ordered Bayer dithering for fades.
## Art that is directional faces right. Safe to re-run: it rewrites every sheet, so
## change the drawing here rather than the PNGs. Then re-run the import
## (--headless --path . --import) and tools/build_sprite_frames.gd.
##
## A hero-centred effect has the body centre at the middle of its frame and the
## feet 12 px below it, the same offset SkillData.cast_effect_offset applies.
extends SceneTree

const DIRECTORY: String = "res://assets/sprites/effects/skills"

# Briarwood Ink & Brass VFX palette (4-band ramps + universal #181425 ink-plum rim)
const INK: Color = Color("181425")
const WHITE: Color = Color("f8f5ec")
const HOT: Color = Color("fff7cc")
const ICE_GLINT: Color = Color("e0fbff")
const CYAN: Color = Color("6beeff")
const TEAL: Color = Color("229ac2")
const BLUE: Color = Color("3a7fe0")
const NAVY: Color = Color("1f3b78")
const SILVER: Color = Color("cdd6e4")
const STEEL: Color = Color("637286")
const YELLOW: Color = Color("ffd859")
const GOLD: Color = Color("d19a3a")
const BRASS: Color = Color("966927")
const ORANGE: Color = Color("f7862c")
const RED: Color = Color("e63e3a")
const MAROON: Color = Color("871e30")
const CRIMSON_DEEP: Color = Color("4d1424")
const PALE_PURPLE: Color = Color("eedbff")
const PURPLE: Color = Color("b66bf5")
const VIOLET: Color = Color("6433a6")
const PLUM_DEEP: Color = Color("321c54")
const PALE_GREEN: Color = Color("d8ffd2")
const GREEN: Color = Color("58db74")
const EMERALD: Color = Color("248c52")
const FOREST: Color = Color("174d35")
const DUST: Color = Color("d9c89e")
const DUST_DARK: Color = Color("8f7e5c")
const ROCK_LIGHT: Color = Color("7b8594")
const ROCK: Color = Color("4c5566")
const SOOT: Color = Color("2b253b")

## Four-band crescent ramps: bright leading edge -> highlight -> midtone -> deep tail.
const SLASH_CYAN: Array[Color] = [WHITE, CYAN, TEAL, NAVY]
const SLASH_STEEL: Array[Color] = [WHITE, ICE_GLINT, SILVER, STEEL]
const SLASH_FIRE: Array[Color] = [HOT, YELLOW, ORANGE, RED]
const SLASH_RED: Array[Color] = [HOT, ORANGE, RED, MAROON]
const SLASH_ICE: Array[Color] = [WHITE, CYAN, BLUE, NAVY]

const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var _img: Image = null
var _saved_img: Image = null
var _size: int = 0


func _init() -> void:
	var failed: bool = false
	for effect: Dictionary in _effects():
		failed = not _build(effect) or failed
	quit(1 if failed else 0)


## Every sheet: its file name, frame size, frame count and drawing.
func _effects() -> Array[Dictionary]:
	return [
		{"id": "whirl", "size": 96, "frames": 6, "draw": _whirl},
		{"id": "second_wind", "size": 48, "frames": 8, "draw": _second_wind},
		{"id": "cleave", "size": 112, "frames": 6, "draw": _cleave},
		{"id": "bulwark", "size": 48, "frames": 8, "draw": _bulwark},
		{"id": "firebolt", "size": 24, "frames": 4, "draw": _firebolt},
		{"id": "firebolt_burst", "size": 48, "frames": 7, "draw": _firebolt_burst},
		{"id": "frost_nova", "size": 144, "frames": 8, "draw": _frost_nova},
		{"id": "piercing_arrow", "size": 32, "frames": 4, "draw": _piercing_arrow},
		{"id": "piercing_spark", "size": 24, "frames": 5, "draw": _piercing_spark},
		{"id": "swift_step", "size": 48, "frames": 8, "draw": _swift_step},
		{"id": "whirlwind", "size": 128, "frames": 32, "draw": _whirlwind},
		{"id": "blood_frenzy", "size": 48, "frames": 8, "draw": _blood_frenzy},
		{"id": "meteor", "size": 160, "frames": 20, "draw": _meteor},
		{"id": "arcane_surge", "size": 64, "frames": 10, "draw": _arcane_surge},
		{"id": "shadow_depart", "size": 48, "frames": 8, "draw": _shadow_depart},
		{"id": "shadow_hit", "size": 56, "frames": 7, "draw": _shadow_hit},
		{"id": "vanish", "size": 48, "frames": 8, "draw": _vanish},
		{"id": "flame_brand", "size": 48, "frames": 8, "draw": _flame_brand},
		{"id": "rune_slash", "size": 128, "frames": 8, "draw": _rune_slash},
		{"id": "enchanted_arrow", "size": 32, "frames": 4, "draw": _enchanted_arrow},
		{"id": "volley_burst", "size": 40, "frames": 6, "draw": _volley_burst},
		{"id": "sigil_rune", "size": 80, "frames": 6, "draw": _sigil_rune},
		{"id": "sigil_burst", "size": 96, "frames": 8, "draw": _sigil_burst},
		{"id": "flurry", "size": 56, "frames": 12, "draw": _flurry},
		{"id": "riposte", "size": 48, "frames": 8, "draw": _riposte},
		{"id": "bulwark_aura", "size": 48, "frames": 8, "draw": _bulwark_aura},
		{"id": "swift_step_aura", "size": 48, "frames": 8, "draw": _swift_step_aura},
		{"id": "blood_frenzy_aura", "size": 48, "frames": 8, "draw": _blood_frenzy_aura},
		{"id": "arcane_surge_aura", "size": 64, "frames": 10, "draw": _arcane_surge_aura},
		{"id": "flame_brand_aura", "size": 48, "frames": 8, "draw": _flame_brand_aura},
		{"id": "riposte_aura", "size": 48, "frames": 8, "draw": _riposte_aura},
		{"id": "vanish_aura", "size": 48, "frames": 8, "draw": _vanish_aura},
	]


func _build(effect: Dictionary) -> bool:
	var id: String = effect["id"]
	_size = effect["size"]
	var count: int = effect["frames"]
	var draw: Callable = effect["draw"]
	var sheet: Image = Image.create_empty(_size * count, _size, false, Image.FORMAT_RGBA8)
	for f: int in count:
		_img = Image.create_empty(_size, _size, false, Image.FORMAT_RGBA8)
		_saved_img = null
		draw.call(f, count)
		sheet.blit_rect(_img, Rect2i(0, 0, _size, _size), Vector2i(f * _size, 0))
	var folder: String = ProjectSettings.globalize_path(DIRECTORY)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Could not create %s." % DIRECTORY)
		return false
	var path: String = "%s/%s.png" % [DIRECTORY, id]
	if sheet.save_png(path) != OK:
		printerr("Could not save %s." % path)
		return false
	print("Wrote %s (%d x %d, %d frames)" % [path, _size, _size, count])
	return true


# Ink-rimmed layer staging: draw crisp silhouettes into a scratch layer, add a
# 1px dark Briarwood outline around opaque pixels, and composite onto _img.

func _begin_ink_layer() -> void:
	_saved_img = _img
	_img = Image.create_empty(_size, _size, false, Image.FORMAT_RGBA8)


func _commit_ink_layer(rim_col: Color = INK, rim_vis: float = 1.0) -> void:
	var layer: Image = _img
	_img = _saved_img
	_saved_img = null
	if rim_vis > 0.0:
		for y: int in _size:
			for x: int in _size:
				if layer.get_pixel(x, y).a > 0.45:
					continue
				var near: bool = (
					(x > 0 and layer.get_pixel(x - 1, y).a > 0.45)
					or (x + 1 < _size and layer.get_pixel(x + 1, y).a > 0.45)
					or (y > 0 and layer.get_pixel(x, y - 1).a > 0.45)
					or (y + 1 < _size and layer.get_pixel(x, y + 1).a > 0.45)
				)
				if near:
					_put(x, y, rim_col, rim_vis)
	for y: int in _size:
		for x: int in _size:
			var px: Color = layer.get_pixel(x, y)
			if px.a > 0.0:
				_img.set_pixel(x, y, _img.get_pixel(x, y).blend(px))


# Drawing primitives (crisp pixel art, Bayer-dithered fades)

func _put(x: int, y: int, col: Color, vis: float = 1.0) -> void:
	if x < 0 or y < 0 or x >= _size or y >= _size or vis <= 0.0:
		return
	if vis < 1.0 and float(BAYER[(y & 3) * 4 + (x & 3)]) >= vis * 16.0:
		return
	_img.set_pixel(x, y, _img.get_pixel(x, y).blend(col))


func _disc(cx: float, cy: float, r: float, col: Color, vis: float = 1.0) -> void:
	for y: int in range(int(floorf(cy - r)), int(ceilf(cy + r)) + 1):
		for x: int in range(int(floorf(cx - r)), int(ceilf(cx + r)) + 1):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			if dx * dx + dy * dy <= r * r:
				_put(x, y, col, vis)


func _ring(cx: float, cy: float, r: float, thick: float, col: Color, vis: float = 1.0) -> void:
	_ellipse_ring(cx, cy, r, r, thick, col, vis)


func _jagged_ring(
	cx: float,
	cy: float,
	r: float,
	thick: float,
	col: Color,
	seed_val: float,
	amp: float,
	lobes: float,
	vis: float = 1.0,
) -> void:
	var reach: int = int(ceilf(r + thick + amp)) + 1
	for y: int in range(int(cy) - reach, int(cy) + reach + 1):
		for x: int in range(int(cx) - reach, int(cx) + reach + 1):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			var dist: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var jitter: float = (
				sin(ang * lobes + seed_val) * amp * 0.65
				+ cos(ang * (lobes * 1.7) - seed_val * 1.3) * amp * 0.35
			)
			if absf(dist - (r + jitter)) <= thick * 0.5:
				_put(x, y, col, vis)


func _ellipse_ring(
	cx: float, cy: float, rx: float, ry: float, thick: float, col: Color, vis: float = 1.0
) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var reach_x: int = int(ceilf(rx + thick))
	var reach_y: int = int(ceilf(ry + thick))
	for y: int in range(int(cy) - reach_y, int(cy) + reach_y + 1):
		for x: int in range(int(cx) - reach_x, int(cx) + reach_x + 1):
			var dx: float = (x + 0.5 - cx) / rx
			var dy: float = (y + 0.5 - cy) / ry
			var d: float = sqrt(dx * dx + dy * dy)
			if absf(d - 1.0) * minf(rx, ry) <= thick * 0.5:
				_put(x, y, col, vis)


func _ellipse(cx: float, cy: float, rx: float, ry: float, col: Color, vis: float = 1.0) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	for y: int in range(int(floorf(cy - ry)), int(ceilf(cy + ry)) + 1):
		for x: int in range(int(floorf(cx - rx)), int(ceilf(cx + rx)) + 1):
			var dx: float = (x + 0.5 - cx) / rx
			var dy: float = (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_put(x, y, col, vis)


func _line(a: Vector2, b: Vector2, thick: float, col: Color, vis: float = 1.0) -> void:
	var steps: int = int(ceilf(a.distance_to(b) * 2.0)) + 1
	for i: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / steps)
		_disc(p.x, p.y, maxf(thick * 0.5, 0.55), col, vis)


## A line that narrows from `w0` at `a` to `w1` at `b`.
func _taper(a: Vector2, b: Vector2, w0: float, w1: float, col: Color, vis: float = 1.0) -> void:
	var steps: int = int(ceilf(a.distance_to(b) * 2.0)) + 1
	for i: int in steps + 1:
		var u: float = float(i) / steps
		var p: Vector2 = a.lerp(b, u)
		_disc(p.x, p.y, maxf(lerpf(w0, w1, u) * 0.5, 0.55), col, vis)


## Curling multi-band Briarwood flame plume standing on `base`.
func _flame(
	base: Vector2, height: float, width: float, vis: float = 1.0, curl: float = 0.0
) -> void:
	var h_steps: int = maxi(int(height), 1)
	for i: int in h_steps + 1:
		var u: float = float(i) / float(h_steps)
		var sway: float = sin(u * PI * 1.4 + curl) * width * 0.22 * u
		var half: float = width * 0.5 * pow(1.0 - u, 0.72) + 0.4
		var y: float = base.y - float(i)
		var x0: float = base.x + sway
		var outer: Color = CRIMSON_DEEP if u < 0.2 else (MAROON if u < 0.45 else RED)
		_line(Vector2(x0 - half, y), Vector2(x0 + half, y), 1.0, outer, vis)
		if half > 1.0:
			var mid: Color = RED if u < 0.3 else (ORANGE if u < 0.75 else YELLOW)
			_line(Vector2(x0 - half * 0.65, y), Vector2(x0 + half * 0.65, y), 1.0, mid, vis)
		if half > 1.7 and u < 0.7:
			var core: Color = YELLOW if u > 0.22 else HOT
			_line(Vector2(x0 - half * 0.3, y), Vector2(x0 + half * 0.3, y), 1.0, core, vis)


## Faceted crystal shard pointing from `base` to `tip`, with light/dark halves.
func _crystal(
	base: Vector2,
	tip: Vector2,
	half_w: float,
	col_light: Color,
	col_mid: Color,
	col_dark: Color,
	vis: float = 1.0,
) -> void:
	var axis: Vector2 = tip - base
	var length: float = maxf(axis.length(), 1.0)
	var dir: Vector2 = axis / length
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var steps: int = int(ceilf(length * 2.0)) + 1
	for i: int in steps + 1:
		var u: float = float(i) / float(steps)
		var w: float = half_w * (u / 0.28 if u < 0.28 else (1.0 - u) / 0.72)
		var center: Vector2 = base.lerp(tip, u)
		var side_steps: int = maxi(int(ceilf(w * 2.0)), 1)
		for s: int in range(-side_steps, side_steps + 1):
			var v: float = float(s) / float(side_steps) * w
			var p: Vector2 = center + perp * v
			var col: Color = col_mid
			if v < -w * 0.15:
				col = col_light if u > 0.2 else WHITE
			elif v > w * 0.25:
				col = col_dark
			_put(int(p.x), int(p.y), col, vis)


## Four-pointed diamond pixel sparkle.
func _star(cx: float, cy: float, r: float, col: Color, vis: float = 1.0) -> void:
	_line(Vector2(cx - r, cy), Vector2(cx + r, cy), 1.0, col, vis)
	_line(Vector2(cx, cy - r), Vector2(cx, cy + r), 1.0, col, vis)
	if r >= 3.0:
		_disc(cx, cy, maxf(r * 0.28, 1.0), WHITE, vis)
	else:
		_put(int(cx), int(cy), WHITE, vis)


func _plus(cx: float, cy: float, arm: float, col: Color, vis: float = 1.0) -> void:
	_line(Vector2(cx - arm, cy), Vector2(cx + arm, cy), 1.0, col, vis)
	_line(Vector2(cx, cy - arm), Vector2(cx, cy + arm), 1.0, col, vis)


## Jagged ground crack / fissure from `a` to `b`.
func _crack(
	a: Vector2, b: Vector2, segs: int, jitter: float, thick: float, col: Color,
	seed_key: int, vis: float = 1.0
) -> void:
	var dir: Vector2 = (b - a).normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var prev: Vector2 = a
	for i: int in range(1, segs + 1):
		var u: float = float(i) / float(segs)
		var next: Vector2 = a.lerp(b, u)
		if i < segs:
			next += perp * ((_rnd(seed_key + i * 13) - 0.5) * 2.0 * jitter)
		_taper(prev, next, thick * (1.0 - u * 0.4), thick * (1.0 - u * 0.7), col, vis)
		prev = next


## Billowing multi-tone smoke puff (shadow rim + body + highlight crescent).
func _smoke_puff(
	cx: float, cy: float, r: float, col_base: Color, col_mid: Color, col_hi: Color,
	vis: float = 1.0
) -> void:
	_disc(cx, cy, r, col_base, vis)
	_disc(cx - r * 0.16, cy - r * 0.18, r * 0.72, col_mid, vis)
	_disc(cx - r * 0.3, cy - r * 0.32, r * 0.36, col_hi, vis * 0.9)


## Layered 4-band Briarwood crescent slash (`cols` = edge, head, mid, tail).
func _crescent(
	cx: float,
	cy: float,
	r_out: float,
	width: float,
	a_tail: float,
	a_head: float,
	cols: Array[Color],
	vis: float = 1.0,
) -> void:
	var span: float = a_head - a_tail
	if span <= 0.0 or span >= TAU:
		return
	var reach: int = int(ceilf(r_out)) + 1
	for y: int in range(int(cy) - reach, int(cy) + reach + 1):
		for x: int in range(int(cx) - reach, int(cx) + reach + 1):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			var r: float = sqrt(dx * dx + dy * dy)
			if r > r_out or r < r_out - width:
				continue
			var d: float = wrapf(atan2(dy, dx) - a_tail, 0.0, TAU)
			if d > span:
				continue
			var u: float = d / span
			var w_here: float = width * pow(sin(PI * u), 0.72)
			if r < r_out - w_here:
				continue
			var radial: float = (r - (r_out - w_here)) / maxf(w_here, 0.01)
			var col: Color = cols[3]
			if radial > 0.74 and u > 0.18:
				col = cols[0]
			elif (radial > 0.44 and u > 0.25) or u > 0.76:
				col = cols[1]
			elif radial > 0.22 or u > 0.42:
				col = cols[2]
			_put(x, y, col, vis)


func _rnd(key: int) -> float:
	return fposmod(sin(float(key) * 12.9898 + 4.1414) * 43758.5453, 1.0)


func _polar(cx: float, cy: float, r: float, angle: float) -> Vector2:
	return Vector2(cx + cos(angle) * r, cy + sin(angle) * r)


func _t(f: int, n: int) -> float:
	return f / (n - 1.0)


func _out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


func _in(t: float) -> float:
	return t * t


func _fade_end(f: int, n: int, frames: int) -> float:
	return clampf((n - f) / float(frames + 1), 0.0, 1.0)


func _fade_in(f: int, frames: int) -> float:
	return clampf((f + 1) / float(frames + 1), 0.0, 1.0)


# Novice

func _whirl(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var r: float = lerpf(22.0, 41.0, _out(t))
	var vis: float = _fade_end(f, n, 2)
	_ring(48.0, 48.0, r - 3.0, 4.0, Color(CYAN, 0.16 * vis))
	_begin_ink_layer()
	for k: int in 3:
		var head: float = t * TAU * 0.85 + k * TAU / 3.0
		_crescent(48.0, 48.0, r, 9.0, head - 1.7, head, SLASH_CYAN, vis)
		_crescent(48.0, 48.0, r - 6.0, 4.0, head - 1.2, head - 0.15, SLASH_STEEL, vis * 0.85)
	_commit_ink_layer(INK, vis)
	for k: int in 9:
		var a: float = k * TAU / 9.0 + t * 3.4
		var p: Vector2 = _polar(48.0, 48.0, r + 3.0 + _rnd(k) * 5.0 + t * 3.0, a)
		if k % 3 == 0:
			_star(p.x, p.y, 2.0, ICE_GLINT, vis)
		else:
			_put(int(p.x), int(p.y), CYAN, vis * 0.9)


func _second_wind(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var life: float = minf(_fade_in(f, 1), _fade_end(f, n, 3))
	var ring_y: float = lerpf(37.0, 9.0, t)
	_ellipse(24.0, 38.0, 14.0, 4.5, Color(GREEN, 0.22 * life))
	_begin_ink_layer()
	_ellipse_ring(24.0, ring_y + 5.0, 11.0, 3.2, 2.0, EMERALD, life * 0.8)
	_ellipse_ring(24.0, ring_y, 14.0, 4.5, 3.0, GREEN, life)
	_ellipse_ring(24.0, ring_y, 14.0, 4.5, 1.2, PALE_GREEN, life)
	for i: int in 6:
		var x: float = 24.0 + (i - 2.5) * 6.0 + (_rnd(i) - 0.5) * 3.0
		var y: float = 40.0 - _rnd(i + 20) * 8.0 - t * (19.0 + _rnd(i + 9) * 11.0)
		var vis: float = minf(1.0, t * 5.0) * (1.0 - t * 0.45) * life
		_plus(x, y, 2.5, PALE_GREEN if i % 2 == 0 else GREEN, vis)
		_put(int(x), int(y), HOT, vis)
	_commit_ink_layer(FOREST, life * 0.9)
	for i: int in 10:
		var x: float = 24.0 + (_rnd(i + 40) - 0.5) * 32.0
		var y: float = 42.0 - _rnd(i + 60) * 8.0 - t * (12.0 + _rnd(i + 80) * 24.0)
		_put(int(x), int(y), HOT if i % 3 == 0 else WHITE, life)


func _cleave(f: int, n: int) -> void:
	var from: float = deg_to_rad(-88.0)
	var span: float = deg_to_rad(176.0)
	var head_p: float = minf(1.0, (f + 1) / 3.8)
	var tail_p: float = 0.0 if f <= 1 else (f - 1) * 0.22
	var vis: float = _fade_end(f, n, 2)
	var head: float = from + span * head_p
	var tail: float = from + span * tail_p
	var glow_ramp: Array[Color] = [ORANGE, RED, MAROON, CRIMSON_DEEP]
	_crescent(56.0, 56.0, 52.0, 18.0, tail, head, glow_ramp, vis * 0.35)
	_begin_ink_layer()
	_crescent(56.0, 56.0, 50.0, 16.0, tail, head, SLASH_FIRE, vis)
	_crescent(56.0, 56.0, 36.0, 6.0, tail + 0.22, head - 0.08, SLASH_RED, vis * 0.85)
	_commit_ink_layer(INK, vis)
	for i: int in 10:
		var a: float = lerpf(tail + 0.3, head + 0.2, _rnd(i + 2))
		var p: Vector2 = _polar(56.0, 56.0, 44.0 + _rnd(i + 7) * 11.0 + f, a)
		if i % 3 == 0:
			_star(p.x, p.y, 2.0, HOT, vis)
		else:
			_put(int(p.x), int(p.y), YELLOW if i % 2 == 0 else ORANGE, vis)


# Warrior

func _bulwark(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var grow: float = lerpf(1.22, 1.0, minf(1.0, f / 3.0))
	var vis: float = minf(_fade_in(f, 1), _fade_end(f, n, 2))
	var rx: float = 15.0 * grow
	var ry: float = 20.0 * grow
	_ellipse(24.0, 23.0, rx, ry, Color(BLUE, 0.22 * vis))
	_begin_ink_layer()
	_ellipse_ring(24.0, 23.0, rx, ry, 2.6, BLUE, vis)
	_ellipse_ring(24.0, 23.0, rx - 1.5, ry - 1.5, 1.4, NAVY, vis * 0.9)
	_crescent(24.0, 23.0, ry - 0.5, 4.5, deg_to_rad(195.0), deg_to_rad(275.0), SLASH_ICE, vis)
	for k: int in 4:
		var a: float = k * TAU / 4.0
		var rivet: Vector2 = Vector2(24.0 + cos(a) * rx, 23.0 + sin(a) * ry)
		_disc(rivet.x, rivet.y, 1.8, GOLD, vis)
		_put(int(rivet.x), int(rivet.y), HOT, vis)
	_commit_ink_layer(INK, vis)
	var glint: float = deg_to_rad(205.0) + t * TAU * 0.65
	var spot: Vector2 = Vector2(24.0 + cos(glint) * rx, 23.0 + sin(glint) * ry)
	_star(spot.x, spot.y, 3.0, WHITE, vis)
	for i: int in 6:
		var a: float = i * TAU / 6.0 + 0.5
		var p: Vector2 = _polar(24.0, 23.0, ry + 1.5 + t * 3.5, a)
		_put(int(p.x), int(p.y), CYAN if i % 2 == 0 else ICE_GLINT, vis * (1.0 - t * 0.7))


# Mage

func _firebolt(f: int, _n: int) -> void:
	_begin_ink_layer()
	for i: int in 7:
		var x: float = 13.0 - i * 1.9
		var y: float = 12.0 + sin(f * 1.6 + i * 1.1) * 1.4
		var r: float = 3.5 - i * 0.42
		var col: Color = ORANGE if i < 2 else (RED if i < 5 else MAROON)
		_disc(x, y, r, col, 1.0 - i * 0.08)
	_disc(15.5, 12.0, 4.6, MAROON)
	_disc(15.8, 12.0, 3.8, RED)
	_disc(16.0, 12.0, 2.8, ORANGE)
	_disc(16.5, 12.0, 1.9, YELLOW)
	_disc(17.0, 12.0, 1.0, HOT)
	_commit_ink_layer(INK, 1.0)
	for i: int in 3:
		var sx: int = 3 + ((i * 5 + f * 3) % 10)
		var sy: int = 8 + ((f * 2 + i * 3) % 9)
		_put(sx, sy, HOT if i == 0 else YELLOW)


func _firebolt_burst(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 2)
	var r: float = lerpf(6.0, 20.0, _out(t))
	_disc(24.0, 24.0, r + 2.0, Color(ORANGE, 0.2 * vis))
	_begin_ink_layer()
	if f < 4:
		for k: int in 6:
			var a: float = k * TAU / 6.0 + f * 0.2
			var lobe: Vector2 = _polar(24.0, 24.0, r * 0.42, a)
			_disc(lobe.x, lobe.y, r * 0.56, MAROON, vis)
		_disc(24.0, 24.0, r * 0.92, RED, vis)
		_disc(24.0, 24.0, r * 0.7, ORANGE, vis)
		_disc(24.0, 24.0, r * 0.46, YELLOW, vis)
		_disc(24.0, 24.0, r * 0.24, HOT, vis)
	else:
		_jagged_ring(24.0, 24.0, r, 4.5 - t * 2.0, MAROON, 1.2, 2.0, 6.0, vis)
		_jagged_ring(24.0, 24.0, r - 1.0, 2.8 - t, RED, 1.2, 2.0, 6.0, vis)
		_jagged_ring(24.0, 24.0, r - 1.5, 1.5, ORANGE, 1.2, 1.5, 6.0, vis)
		for i: int in 4:
			var a: float = i * TAU / 4.0 + 0.6
			var sm: Vector2 = _polar(24.0, 24.0, r * 0.65, a) + Vector2(0.0, -t * 5.0)
			_smoke_puff(sm.x, sm.y, 3.2, SOOT, ROCK, DUST_DARK, vis * 0.75)
	_commit_ink_layer(INK, vis)
	for i: int in 10:
		var a: float = i * TAU / 10.0 + _rnd(i) * 0.5
		var d: float = r * (0.75 + _rnd(i + 3) * 0.45) + t * 5.0
		var p: Vector2 = _polar(24.0, 24.0, d, a)
		if i % 3 == 0:
			_star(p.x, p.y, 2.0, HOT, vis)
		else:
			_put(int(p.x), int(p.y), YELLOW if i % 2 == 0 else ORANGE, vis)


func _frost_nova(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var r: float = lerpf(10.0, 58.0, _out(minf(1.0, t * 1.22)))
	var vis: float = _fade_end(f, n, 2)
	_disc(72.0, 72.0, r, Color(CYAN, 0.14 * vis))
	for c: int in 6:
		var ca: float = c * TAU / 6.0 + 0.25
		_crack(
			Vector2(72.0, 72.0), _polar(72.0, 72.0, r * 0.9, ca), 4, 3.0, 1.6,
			ICE_GLINT, c * 17, vis * 0.65
		)
	_begin_ink_layer()
	_jagged_ring(72.0, 72.0, r, lerpf(8.5, 4.0, t), NAVY, 0.7, 2.6, 12.0, vis)
	_jagged_ring(72.0, 72.0, r + 0.5, lerpf(5.5, 2.8, t), BLUE, 0.7, 2.6, 12.0, vis)
	_jagged_ring(72.0, 72.0, r + 1.5, 2.4, CYAN, 0.7, 2.2, 12.0, vis)
	_jagged_ring(72.0, 72.0, r + 2.2, 1.0, WHITE, 0.7, 1.8, 12.0, vis)
	if f >= 1:
		for k: int in 12:
			var a: float = k * TAU / 12.0 + 0.25
			var reach: float = r if f < 5 else 58.0
			var spike_len: float = 9.0 + _rnd(k) * 7.0
			var base: Vector2 = _polar(72.0, 72.0, reach - 3.0, a)
			var tip: Vector2 = _polar(72.0, 72.0, reach + spike_len, a)
			_crystal(base, tip, 3.2 if k % 2 == 0 else 2.2, ICE_GLINT, CYAN, NAVY, vis)
	_commit_ink_layer(INK, vis)
	for i: int in 12:
		var a: float = _rnd(i + 50) * TAU + t * 0.5
		var d: float = r * (0.25 + 0.85 * _rnd(i + 70))
		var p: Vector2 = _polar(72.0, 72.0, d, a)
		_star(p.x, p.y, 2.5 if i % 3 == 0 else 1.5, WHITE, vis * (1.0 - t * 0.35))


# Ranger

func _piercing_arrow(f: int, _n: int) -> void:
	for i: int in 20:
		var x: float = 21.0 - i
		var spread: float = 1.0 + i * 0.11
		var fade: float = (1.0 - i / 20.0) * 0.45
		_disc(x, 16.0, spread, YELLOW if i < 9 else GOLD, fade)
	_begin_ink_layer()
	_line(Vector2(6.0, 16.0), Vector2(24.0, 16.0), 2.4, GOLD)
	_line(Vector2(6.0, 16.0), Vector2(24.0, 16.0), 1.0, HOT)
	for y: int in range(11, 22):
		for x: int in range(23, 30):
			if absf(y + 0.5 - 16.0) <= (29.5 - x) * 0.68:
				var col: Color = WHITE if y < 16 else (SILVER if x > 25 else STEEL)
				_put(x, y, col)
	_line(Vector2(4.0, 12.0), Vector2(9.0, 16.0), 1.4, GOLD)
	_line(Vector2(4.0, 20.0), Vector2(9.0, 16.0), 1.4, BRASS)
	_commit_ink_layer(INK, 1.0)
	var ring_x: float = 9.0 + float(f) * 4.5
	_line(Vector2(ring_x, 12.0), Vector2(ring_x, 20.0), 1.0, ICE_GLINT, 0.9)
	for i: int in 4:
		_put(2 + int(_rnd(i + f * 5) * 14.0), 11 + int(_rnd(i + 9 + f * 3) * 10.0), HOT)


func _piercing_spark(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 2)
	_begin_ink_layer()
	_star(12.0, 12.0, lerpf(9.0, 4.0, t), YELLOW, vis)
	_star(12.0, 12.0, lerpf(6.0, 2.0, t), HOT, vis)
	_ring(12.0, 12.0, lerpf(3.0, 9.5, _out(t)), 1.6, GOLD, vis)
	_commit_ink_layer(INK, vis)
	for i: int in 6:
		var a: float = i * TAU / 6.0 + 0.4
		var p: Vector2 = _polar(12.0, 12.0, lerpf(4.0, 11.0, _out(t)), a)
		_put(int(p.x), int(p.y), WHITE, vis)


func _swift_step(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var life: float = _fade_end(f, n, 2)
	var puff: float = _out(t)
	_ellipse_ring(24.0, 38.0, lerpf(6.0, 18.0, puff), lerpf(2.0, 6.0, puff), 1.4, GOLD, life)
	_begin_ink_layer()
	for side: int in [-1, 1]:
		var x: float = 24.0 + side * lerpf(5.0, 16.0, puff)
		var y: float = 36.0 - puff * 3.5
		_smoke_puff(x, y, lerpf(3.2, 5.5, puff), DUST_DARK, DUST, WHITE, life)
	for rise: int in 3:
		var phase: float = fposmod(t * 1.6 - rise * 0.3, 1.0)
		if t * 1.6 < rise * 0.3:
			continue
		var y: float = lerpf(40.0, 5.0, phase)
		var bright: float = sin(phase * PI) * life
		_line(Vector2(14.0, y + 7.0), Vector2(24.0, y), 2.4, GOLD, bright)
		_line(Vector2(24.0, y), Vector2(34.0, y + 7.0), 2.4, GOLD, bright)
		_line(Vector2(15.0, y + 6.5), Vector2(24.0, y), 1.2, HOT, bright)
		_line(Vector2(24.0, y), Vector2(33.0, y + 6.5), 1.2, HOT, bright)
	_commit_ink_layer(INK, life)
	for i: int in 6:
		var x: float = 24.0 + (_rnd(i + 15) - 0.5) * 32.0
		var y: float = 38.0 - t * (16.0 + _rnd(i + 25) * 16.0)
		var streak: Color = PALE_GREEN if i % 2 == 0 else HOT
		_line(Vector2(x, y), Vector2(x, y + 4.0), 1.0, streak, life)


# Berserker

func _whirlwind(f: int, n: int) -> void:
	var vis: float = minf(_fade_in(f, 2), _fade_end(f, n, 3))
	var spin: float = f * deg_to_rad(33.0)
	_ring(64.0, 64.0, 48.0, 12.0, Color(RED, 0.12 * vis))
	_begin_ink_layer()
	var layers: Array[Dictionary] = [
		{"r": 58.0, "w": 10.5, "span": 1.65, "turn": 1.0, "cols": SLASH_RED},
		{"r": 46.0, "w": 8.0, "span": 1.4, "turn": -1.35, "cols": SLASH_FIRE},
		{"r": 34.0, "w": 5.5, "span": 1.2, "turn": 1.7, "cols": SLASH_STEEL},
	]
	for layer: Dictionary in layers:
		var turn: float = layer["turn"]
		for k: int in 3:
			var head: float = spin * turn + k * TAU / 3.0
			_crescent(
				64.0, 64.0, layer["r"], layer["w"], head - float(layer["span"]), head,
				layer["cols"], vis
			)
	_commit_ink_layer(INK, vis)
	var since_hit: int = f % 8
	if since_hit < 3:
		var r: float = lerpf(24.0, 59.0, since_hit / 2.0)
		var p_vis: float = vis * (1.0 - since_hit / 3.0)
		_jagged_ring(64.0, 64.0, r, 2.5, HOT, float(f), 2.0, 10.0, p_vis)
	for i: int in 12:
		var a: float = spin * 0.55 + i * TAU / 12.0
		var p: Vector2 = _polar(64.0, 64.0, 36.0 + _rnd(i) * 22.0, a)
		if i % 4 == 0:
			_star(p.x, p.y, 2.0, HOT, vis)
		else:
			_put(int(p.x), int(p.y), YELLOW if i % 2 == 0 else ORANGE, vis)


func _blood_frenzy(f: int, n: int) -> void:
	var life: float = minf(_fade_in(f, 1), _fade_end(f, n, 2))
	var pulse: float = fposmod(f / 4.0, 1.0)
	var r: float = lerpf(7.0, 21.0, _out(pulse))
	var p_vis: float = life * (1.0 - pulse * 0.45)
	_begin_ink_layer()
	_jagged_ring(24.0, 23.0, r, 3.6 - pulse * 1.8, MAROON, float(f), 1.6, 8.0, p_vis)
	_jagged_ring(24.0, 23.0, r, 1.8 - pulse * 0.8, RED, float(f), 1.6, 8.0, p_vis)
	for side: int in [-1, 1]:
		for j: int in 2:
			var x: float = 24.0 + side * (9.0 + j * 6.0)
			var height: float = 10.0 + 5.0 * sin(f * 1.7 + j + side) - j * 2.0
			_flame(Vector2(x, 40.0 - j * 3.0), height, 6.2 - j, life, float(f) * 0.5 + j)
	_commit_ink_layer(INK, life)
	for k: int in 10:
		var a: float = k * TAU / 10.0 + 0.2
		var inner: float = r + 1.0
		var outer: float = r + 4.0 + (k % 2) * 4.0 * (1.0 - pulse)
		_line(_polar(24.0, 23.0, inner, a), _polar(24.0, 23.0, outer, a), 1.0, HOT, life)


# Archmage

func _meteor(f: int, _n: int) -> void:
	var impact: Vector2 = Vector2(80.0, 82.0)
	if f < 12:
		_meteor_fall(f, impact)
	else:
		_meteor_blast(f - 12, impact)


func _meteor_fall(f: int, impact: Vector2) -> void:
	var p: float = (f + 1) / 12.0
	var pos: Vector2 = impact + Vector2(46.0, -76.0) * (1.0 - p)
	var heading: Vector2 = Vector2(-46.0, 76.0).normalized()
	if f >= 3:
		var warn_rx: float = lerpf(12.0, 36.0, p)
		var warn_ry: float = lerpf(5.0, 15.0, p)
		_ellipse(impact.x, impact.y, warn_rx, warn_ry, Color(RED, 0.2 * p))
		_ellipse_ring(impact.x, impact.y, warn_rx, warn_ry, 2.0, ORANGE, 0.45 + 0.5 * p)
		_ellipse_ring(
			impact.x, impact.y, warn_rx * 0.6, warn_ry * 0.6, 1.0, YELLOW, 0.4 + 0.5 * p
		)
	_begin_ink_layer()
	for i: int in 18:
		var d: float = i * 2.8
		var at: Vector2 = pos - heading * d
		var col: Color = YELLOW if i < 3 else (ORANGE if i < 7 else (RED if i < 12 else SOOT))
		var sz: float = maxf(1.4, lerpf(8.5, 2.2, i / 17.0))
		_disc(at.x + sin(f * 1.3 + i) * 1.5, at.y, sz, col, 1.0 - i * 0.04)
	var mr: float = lerpf(7.5, 11.5, p)
	_disc(pos.x, pos.y, mr + 1.5, ORANGE)
	_disc(pos.x, pos.y, mr, ROCK)
	_disc(pos.x - 1.5, pos.y - 1.5, mr * 0.55, ROCK_LIGHT)
	_disc(pos.x + 1.5, pos.y + 1.5, mr * 0.55, SOOT)
	_line(pos + Vector2(-mr * 0.5, -1.0), pos + Vector2(mr * 0.4, 2.0), 1.4, ORANGE)
	_line(pos + Vector2(0.0, -mr * 0.45), pos + Vector2(-2.0, mr * 0.4), 1.2, YELLOW)
	_disc(pos.x + 2.0, pos.y + 1.0, 2.2, HOT, 0.9)
	_commit_ink_layer(INK, 1.0)
	for i: int in 6:
		var back: Vector2 = pos - heading * (10.0 + _rnd(i + f * 7) * 32.0)
		var off: Vector2 = Vector2((_rnd(i + 20) - 0.5) * 14.0, (_rnd(i + 40) - 0.5) * 14.0)
		_put(int(back.x + off.x), int(back.y + off.y), HOT if i % 2 == 0 else YELLOW)


func _meteor_blast(k: int, centre: Vector2) -> void:
	var u: float = k / 7.0
	var vis: float = _fade_end(k, 8, 3)
	var r: float = lerpf(12.0, 44.0, _out(u))
	_ellipse(centre.x, centre.y + 4.0, r * 1.15, r * 0.48, Color(INK, 0.45 * vis))
	for c: int in 8:
		var a: float = c * TAU / 8.0 + 0.15
		var end_pt: Vector2 = Vector2(
			centre.x + cos(a) * r * 1.2, centre.y + 4.0 + sin(a) * r * 0.52
		)
		_crack(centre + Vector2(0.0, 4.0), end_pt, 4, 2.8, 2.2, ORANGE, c * 31, vis)
		_crack(centre + Vector2(0.0, 4.0), end_pt, 4, 2.8, 1.0, YELLOW, c * 31, vis * 0.85)
	_begin_ink_layer()
	var up: Vector2 = Vector2(0.0, -r * 0.16)
	for lobe: int in 7:
		var la: float = lobe * TAU / 7.0 + 0.4
		var lp: Vector2 = _polar(centre.x, centre.y + up.y, r * 0.46, la)
		_disc(lp.x, lp.y, r * 0.58, MAROON, vis)
	_disc(centre.x, centre.y + up.y, r * 0.94, RED, vis)
	_disc(centre.x, centre.y + up.y, r * 0.74, ORANGE, vis)
	_disc(centre.x, centre.y + up.y, r * 0.5 * (1.0 - u * 0.45), YELLOW, vis)
	_disc(centre.x, centre.y + up.y, r * 0.28 * (1.0 - u * 0.8), HOT, vis)
	if k < 5:
		var sr: float = lerpf(14.0, 56.0, _out(u))
		_jagged_ring(centre.x, centre.y, sr, 4.0 - u * 2.0, YELLOW, 2.1, 3.0, 12.0, vis)
		_jagged_ring(centre.x, centre.y, sr, 1.6, HOT, 2.1, 3.0, 12.0, vis)
	for i: int in 10:
		var a: float = i * TAU / 10.0 + _rnd(i) * 0.5
		var d: float = lerpf(10.0, 46.0 + _rnd(i + 3) * 14.0, _out(u))
		var at: Vector2 = _polar(centre.x, centre.y, d, a) + Vector2(0.0, u * u * 16.0 - u * 14.0)
		_disc(at.x, at.y, 2.6 if i % 2 == 0 else 1.8, ROCK if i % 2 == 0 else ORANGE, vis)
		if i % 2 == 0:
			_put(int(at.x - 1.0), int(at.y - 1.0), ROCK_LIGHT, vis)
	if k >= 2:
		for i: int in 6:
			var drift: float = centre.y - 10.0 - (k - 1) * 7.0 - _rnd(i) * 10.0
			var at: Vector2 = Vector2(centre.x + (_rnd(i + 30) - 0.5) * 56.0, drift)
			_smoke_puff(at.x, at.y, 6.5, SOOT, ROCK, DUST_DARK, vis * 0.8)
	_commit_ink_layer(INK, vis)


func _arcane_surge(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var life: float = minf(_fade_in(f, 1), _fade_end(f, n, 2))
	var feet: float = 44.0
	_ellipse(32.0, feet, 25.0, 8.5, Color(VIOLET, 0.28 * life))
	_begin_ink_layer()
	_ellipse_ring(32.0, feet, 26.0, 9.0, 2.6, PURPLE, life)
	_ellipse_ring(32.0, feet, 18.0, 6.2, 1.4, PALE_PURPLE, life * 0.9)
	for k: int in 12:
		var a: float = k * TAU / 12.0 + t * 1.6
		var p: Vector2 = Vector2(32.0 + cos(a) * 26.0, feet + sin(a) * 9.0)
		var tick_col: Color = WHITE if k % 3 == 0 else PALE_PURPLE
		_line(Vector2(p.x, p.y - 1.0), Vector2(p.x, p.y - 4.0), 1.4, tick_col, life)
	for c: int in 6:
		var a: float = c * TAU / 6.0 + 0.45
		var x: float = 32.0 + cos(a) * 21.0
		var base: float = feet + sin(a) * 7.0
		var height: float = minf(1.0, t * 2.8) * (16.0 + _rnd(c) * 12.0)
		_taper(Vector2(x, base), Vector2(x, base - height), 2.8, 1.0, VIOLET, life * 0.85)
		_taper(Vector2(x, base), Vector2(x, base - height * 0.9), 1.4, 0.6, PALE_PURPLE, life * 0.9)
	_commit_ink_layer(INK, life * 0.9)
	for i: int in 10:
		var x: float = 32.0 + (_rnd(i + 5) - 0.5) * 40.0
		var y: float = 46.0 - _rnd(i + 25) * 12.0 - t * (16.0 + _rnd(i + 45) * 24.0)
		var col: Color = WHITE if i % 2 == 0 else PALE_PURPLE
		_star(x, y, 2.0 if i % 3 == 0 else 1.2, col, life)


# Assassin

func _shadow_depart(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 3)
	_begin_ink_layer()
	for i: int in 9:
		var a: float = i * TAU / 9.0 + _rnd(i) * 0.4
		var d: float = lerpf(3.0, 15.0 + _rnd(i + 4) * 5.0, _out(t))
		var r: float = lerpf(4.5, 7.2, t)
		var at: Vector2 = _polar(24.0, 24.0, d, a) + Vector2(0.0, -t * 5.0)
		_smoke_puff(at.x, at.y, r, PLUM_DEEP, VIOLET, PURPLE, vis)
	_smoke_puff(24.0, 24.0, lerpf(9.5, 3.0, t), INK, PLUM_DEEP, VIOLET, vis)
	_commit_ink_layer(INK, vis)
	for i: int in 6:
		var p: Vector2 = _polar(24.0, 24.0, lerpf(6.0, 21.0, _out(t)), i * TAU / 6.0 + 0.8)
		_star(p.x, p.y, 2.0 if i % 2 == 0 else 1.0, PALE_PURPLE, vis * (1.0 - t * 0.7))


func _shadow_hit(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 2)
	var slashes: Array[Array] = [
		[Vector2(6.0, 8.0), Vector2(50.0, 48.0), 0],
		[Vector2(50.0, 8.0), Vector2(6.0, 48.0), 1],
	]
	if f >= 1 and f <= 3:
		_disc(28.0, 28.0, 12.0, Color(PLUM_DEEP, 0.55 * vis))
	_begin_ink_layer()
	for slash: Array in slashes:
		var delay: int = slash[2]
		var p: float = clampf((f - delay + 1) / 2.0, 0.0, 1.0)
		if p <= 0.0:
			continue
		var from: Vector2 = slash[0]
		var to: Vector2 = from.lerp(slash[1], p)
		var thick: float = 5.2 - t * 2.8
		_taper(from, to, thick * 0.5, thick + 1.8, VIOLET, vis)
		_taper(from, to, thick * 0.35, thick, PURPLE, vis)
		_taper(from, to, 1.0, maxf(thick - 2.2, 1.2), WHITE, vis)
	_commit_ink_layer(INK, vis)
	if f >= 2 and f <= 4:
		_star(28.0, 28.0, 11.0 - f * 1.2, WHITE, vis)
		_star(28.0, 28.0, 7.0 - f * 0.6, PALE_PURPLE, vis)
	if f >= 2:
		for i: int in 10:
			var p: Vector2 = _polar(
				28.0, 28.0, 9.0 + (f - 1) * 4.0 + _rnd(i) * 6.0, i * TAU / 10.0 + 0.2
			)
			_put(int(p.x), int(p.y), WHITE if i % 3 == 0 else PURPLE, vis)


func _vanish(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var gather: float = minf(1.0, t / 0.75)
	var vis: float = _fade_end(f, n, 1)
	_begin_ink_layer()
	for i: int in 9:
		var a: float = i * TAU / 9.0 + t * 2.8
		var d: float = lerpf(16.5, 1.5, _in(gather))
		var r: float = lerpf(5.2, 2.2, gather)
		var at: Vector2 = _polar(24.0, 23.0, d, a)
		if gather < 1.0:
			_smoke_puff(at.x, at.y, r, PLUM_DEEP, VIOLET, PURPLE, vis)
	_commit_ink_layer(INK, vis)
	if f >= 5:
		var burst: float = (f - 5) / 2.0
		_begin_ink_layer()
		_star(24.0, 23.0, lerpf(5.0, 11.0, burst), PALE_PURPLE, vis * (1.0 - burst * 0.45))
		_ring(24.0, 23.0, lerpf(3.0, 15.0, burst), 1.6, PURPLE, vis * (1.0 - burst * 0.55))
		_commit_ink_layer(INK, vis)


# Spellblade

func _flame_brand(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var life: float = minf(_fade_in(f, 1), _fade_end(f, n, 2))
	var rise: float = minf(1.0, f / 3.0)
	_ellipse(24.0, 37.0, 17.0, 5.5, Color(ORANGE, 0.2 * life))
	_begin_ink_layer()
	_ellipse_ring(24.0, 37.0, 16.5, 5.2, 1.8, GOLD, life * 0.9)
	for k: int in 7:
		var a: float = k * TAU / 7.0 + t * 1.2
		var x: float = 24.0 + cos(a) * 14.0
		var base: float = 37.0 + sin(a) * 5.0
		var height: float = (8.0 + 6.0 * _rnd(k) + 3.0 * sin(f * 1.9 + k)) * rise
		_flame(Vector2(x, base), height, 5.5, life, float(f) * 0.6 + k)
	_commit_ink_layer(INK, life)
	for i: int in 9:
		var x: float = 24.0 + (_rnd(i + 3) - 0.5) * 30.0
		var y: float = 35.0 - _rnd(i + 9) * 8.0 - t * (12.0 + _rnd(i + 20) * 22.0)
		var col: Color = HOT if i % 3 == 0 else (YELLOW if i % 2 == 0 else ORANGE)
		_put(int(x), int(y), col, life)


func _rune_slash(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var sweep: float = _out(minf(1.0, (f + 1) / 3.0))
	var head: float = lerpf(deg_to_rad(-100.0), deg_to_rad(260.0), sweep)
	var slash_vis: float = _fade_end(f, 5, 2) if f < 5 else 0.0
	_begin_ink_layer()
	_crescent(64.0, 64.0, 55.0, 12.0, head - 2.7, head, SLASH_FIRE, slash_vis)
	_crescent(64.0, 64.0, 44.0, 4.5, head - 2.1, head - 0.2, SLASH_RED, slash_vis * 0.8)
	_commit_ink_layer(INK, slash_vis)
	if f < 2:
		return
	var life: float = minf(_fade_in(f - 2, 1), _fade_end(f, n, 2))
	var grow: float = _out(minf(1.0, (f - 1) / 2.0))
	var r: float = lerpf(13.0, 29.0, grow)
	var flicker: float = 1.0 if f % 2 == 0 else 0.85
	_disc(64.0, 64.0, r, Color(ORANGE, 0.16 * life))
	_begin_ink_layer()
	_ring(64.0, 64.0, r, 2.8, ORANGE, life * flicker)
	_ring(64.0, 64.0, r - 4.5, 1.4, YELLOW, life * 0.9)
	var turn: float = t * 0.75
	for tri: int in 2:
		var pts: Array[Vector2] = []
		for v: int in 3:
			pts.append(_polar(64.0, 64.0, r * 0.78, turn + tri * PI / 3.0 + v * TAU / 3.0))
		for v: int in 3:
			_line(pts[v], pts[(v + 1) % 3], 1.4, YELLOW if tri == 0 else HOT, life)
	for k: int in 8:
		var a: float = k * TAU / 8.0 + turn
		_line(_polar(64.0, 64.0, r + 1.0, a), _polar(64.0, 64.0, r + 5.0, a), 1.4, GOLD, life)
	_disc(64.0, 64.0, 2.8, HOT, life)
	_commit_ink_layer(INK, life)
	for i: int in 10:
		var a: float = i * TAU / 10.0 + _rnd(i) * 0.5
		var p: Vector2 = _polar(64.0, 64.0, r + 3.0 + _rnd(i + 5) * 7.0, a) + Vector2(0.0, -t * 7.0)
		_star(p.x, p.y, 1.5, HOT if i % 2 == 0 else YELLOW, life)


# Arcane Archer

func _enchanted_arrow(f: int, _n: int) -> void:
	for i: int in 20:
		var wobble: float = sin(f * 1.5 + i * 0.7) * 1.4
		_disc(21.0 - i, 16.0 + wobble, 1.1 + i * 0.09, PURPLE, (1.0 - i / 20.0) * 0.5)
	_begin_ink_layer()
	_line(Vector2(6.0, 16.0), Vector2(24.0, 16.0), 2.4, PURPLE)
	_line(Vector2(6.0, 16.0), Vector2(24.0, 16.0), 1.0, WHITE)
	for y: int in range(11, 22):
		for x: int in range(23, 30):
			if absf(y + 0.5 - 16.0) <= (29.5 - x) * 0.68:
				var col: Color = WHITE if y < 16 else (PALE_PURPLE if x > 25 else PURPLE)
				_put(x, y, col)
	_line(Vector2(4.0, 12.0), Vector2(9.0, 16.0), 1.4, PALE_PURPLE)
	_line(Vector2(4.0, 20.0), Vector2(9.0, 16.0), 1.4, VIOLET)
	_commit_ink_layer(INK, 1.0)
	for i: int in 3:
		var x: float = 4.0 + fposmod(f * 6.0 + i * 8.0, 19.0)
		var y: float = 16.0 + (i - 1) * 4.5 + sin(f + i) * 1.5
		_star(x, y, 1.5, WHITE)
	_star(26.0, 16.0, 3.0, PALE_PURPLE, 0.9)


func _volley_burst(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 2)
	_begin_ink_layer()
	if f < 3:
		_disc(20.0, 20.0, 6.0 - f, PURPLE, vis)
		_star(20.0, 20.0, 10.5 - f * 2.0, PALE_PURPLE, vis)
	for i: int in 8:
		var a: float = i * TAU / 8.0 + 0.2
		var near: float = lerpf(2.0, 11.0, _out(t))
		var far: float = lerpf(5.0, 18.0, _out(t))
		_taper(_polar(20.0, 20.0, near, a), _polar(20.0, 20.0, far, a), 2.2, 0.8, PURPLE, vis)
		_taper(_polar(20.0, 20.0, near, a), _polar(20.0, 20.0, far, a), 1.0, 0.5, WHITE, vis)
	var rr: float = lerpf(3.0, 14.5, _out(t))
	_jagged_ring(20.0, 20.0, rr, 1.6, PURPLE, 0.5, 1.0, 8.0, vis * 0.9)
	_commit_ink_layer(INK, vis)
	for i: int in 8:
		var a: float = i * TAU / 8.0 + 0.2
		var tip: Vector2 = _polar(20.0, 20.0, lerpf(5.0, 18.0, _out(t)), a)
		_star(tip.x, tip.y, 1.5, WHITE if i % 2 == 0 else PALE_PURPLE, vis)


func _sigil_rune(f: int, _n: int) -> void:
	var turn: float = f * deg_to_rad(10.0)
	var pulse: float = 1.0 if f % 2 == 0 else 0.85
	_disc(40.0, 40.0, 29.0, Color(PLUM_DEEP, 0.3))
	_begin_ink_layer()
	_ring(40.0, 40.0, 29.0, 2.8, PURPLE, pulse)
	_ring(40.0, 40.0, 23.0, 1.5, VIOLET)
	for k: int in 12:
		var a: float = k * TAU / 12.0 - turn * 3.0
		var reach: float = 3.5 if k % 2 == 0 else 1.5
		_line(
			_polar(40.0, 40.0, 23.5, a), _polar(40.0, 40.0, 23.5 + reach, a),
			1.4, GOLD if k % 4 == 0 else PALE_PURPLE
		)
	for tri: int in 2:
		var pts: Array[Vector2] = []
		for v: int in 3:
			var ang: float = turn + tri * PI / 3.0 + v * TAU / 3.0 - PI / 2.0
			pts.append(_polar(40.0, 40.0, 18.5, ang))
		for v: int in 3:
			_line(pts[v], pts[(v + 1) % 3], 1.4, PURPLE if tri == 0 else PALE_PURPLE)
	_disc(40.0, 40.0, 3.8, VIOLET)
	_disc(40.0, 40.0, 2.2 if f % 2 == 0 else 1.6, WHITE)
	_commit_ink_layer(INK, 0.95)


func _sigil_burst(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 3)
	var r: float = lerpf(24.0, 41.0, _out(t))
	_disc(48.0, 48.0, 32.0 * (1.0 - t * 0.35), Color(PURPLE, 0.25 * vis * (1.0 - t)))
	_begin_ink_layer()
	_disc(48.0, 48.0, 26.0 * (1.0 - t * 0.45), VIOLET, vis * (1.0 - t * 0.7))
	_disc(48.0, 48.0, 18.0 * (1.0 - t * 0.8), PALE_PURPLE, vis * (1.0 - t * 0.8))
	_disc(48.0, 48.0, 10.0 * (1.0 - t), WHITE, vis * (1.0 - t))
	_jagged_ring(48.0, 48.0, r, 5.5 - t * 3.0, PURPLE, 1.4, 2.2, 8.0, vis)
	_jagged_ring(48.0, 48.0, r, 2.2, WHITE, 1.4, 2.2, 8.0, vis)
	if f < 6:
		for k: int in 8:
			var a: float = k * TAU / 8.0 + 0.2
			var from: Vector2 = _polar(48.0, 48.0, r - 2.0, a)
			var to: Vector2 = _polar(48.0, 48.0, r + lerpf(15.0, 5.0, t), a)
			_crystal(from, to, 2.8, WHITE, PALE_PURPLE, VIOLET, vis)
	_commit_ink_layer(INK, vis)
	for i: int in 12:
		var a: float = i * TAU / 12.0 + _rnd(i) * 0.6
		var p: Vector2 = _polar(48.0, 48.0, 12.0 + t * (24.0 + _rnd(i + 4) * 14.0), a)
		var col: Color = WHITE if i % 2 == 0 else PALE_PURPLE
		_star(p.x, p.y, 2.0 if i % 3 == 0 else 1.2, col, vis)


# Duelist

func _flurry(f: int, n: int) -> void:
	var angles: Array[float] = [-35.0, 25.0, -12.0, 42.0, 5.0]
	var starts: Array[int] = [0, 2, 5, 7, 10]
	var vis: float = _fade_end(f, n, 1)
	_begin_ink_layer()
	for k: int in 5:
		var age: int = f - starts[k]
		if age < 0 or age > 2:
			continue
		var a: float = deg_to_rad(angles[k])
		var reach: float = 24.0 if age == 0 else 20.0
		var from: Vector2 = _polar(28.0, 28.0, reach, a + PI)
		var to: Vector2 = _polar(28.0, 28.0, reach * 0.42, a)
		var fade: float = 1.0 - age * 0.32
		var width: float = 5.8 - age * 1.6
		_taper(from, to, 1.2, width + 1.4, BLUE, vis * fade)
		_taper(from, to, 1.0, width, CYAN, vis * fade)
		_taper(from, to, 0.6, maxf(width - 2.6, 1.2), WHITE, vis * fade)
		if age == 0:
			_star(28.0, 28.0, 8.0, HOT, vis)
			_disc(28.0, 28.0, 2.8, WHITE, vis)
		elif age == 1:
			_star(28.0, 28.0, 4.5, CYAN, vis * 0.85)
	_commit_ink_layer(INK, vis)
	for k: int in 5:
		var age: int = f - starts[k]
		if age < 0 or age > 2:
			continue
		var a: float = deg_to_rad(angles[k])
		for i: int in 4:
			var p: Vector2 = _polar(
				28.0, 28.0, 8.0 + age * 4.5 + _rnd(i + k * 5) * 6.0, a + (i - 1.5) * 0.65
			)
			var col: Color = ICE_GLINT if i % 2 == 0 else WHITE
			_put(int(p.x), int(p.y), col, vis * (1.0 - age * 0.3))


func _riposte(f: int, n: int) -> void:
	var t: float = _t(f, n)
	var vis: float = _fade_end(f, n, 2)
	_begin_ink_layer()
	if f < 4:
		_ring(24.0, 23.0, lerpf(21.0, 12.0, _out(f / 3.0)), 1.8, CYAN, vis)
		_ring(24.0, 23.0, lerpf(19.0, 10.0, _out(f / 3.0)), 1.0, WHITE, vis * 0.8)
	if f >= 1 and f <= 6:
		var cross: float = minf(1.0, f / 2.0)
		var reach: float = 17.0 * cross
		for flip: int in [-1, 1]:
			var from: Vector2 = Vector2(24.0 - reach, 23.0 + reach * flip)
			var to: Vector2 = Vector2(24.0 + reach, 23.0 - reach * flip)
			_line(from, to, 3.0, STEEL, vis)
			_line(from, to, 2.0, SILVER, vis)
			_line(from, to, 1.0, WHITE, vis)
			var guard: Vector2 = from.lerp(to, 0.25)
			var side: Vector2 = Vector2(-(to - from).y, (to - from).x).normalized() * 3.8
			_line(guard - side, guard + side, 2.0, GOLD, vis)
			_put(int(guard.x), int(guard.y), HOT, vis)
	_commit_ink_layer(INK, vis)
	if f >= 3 and f <= 5:
		_star(24.0, 23.0, 14.0 - (f - 3) * 3.0, WHITE, vis)
		_star(24.0, 23.0, 7.5, CYAN, vis)
	for i: int in 8:
		var p: Vector2 = _polar(24.0, 23.0, 8.0 + t * 14.0 + _rnd(i) * 4.0, i * TAU / 8.0 + 0.3)
		_put(int(p.x), int(p.y), HOT if i % 3 == 0 else WHITE, vis * (1.0 - t * 0.5))


# Auras — looping periodic buff effects around the hero (clean & readable)

func _climb(f: int, n: int, i: int, count: int) -> float:
	return fposmod(f / float(n) + i / float(count), 1.0)


func _bulwark_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	_ellipse(24.0, 23.0, 15.5, 20.0, Color(BLUE, 0.12))
	_ellipse_ring(24.0, 23.0, 15.5, 20.0, 2.2, Color(INK, 0.55), 0.7)
	_ellipse_ring(24.0, 23.0, 15.5, 20.0, 1.2, BLUE, 0.65 + 0.15 * sin(p * TAU))
	for k: int in 3:
		var a: float = deg_to_rad(210.0) + p * TAU - k * 0.35
		var spot: Vector2 = Vector2(24.0 + cos(a) * 15.5, 23.0 + sin(a) * 20.0)
		var col: Color = WHITE if k == 0 else CYAN
		_star(spot.x, spot.y, 2.5 if k == 0 else 1.2, col, 1.0 - k * 0.28)


func _swift_step_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	var rx: float = 12.5 + 2.0 * sin(p * TAU)
	_ellipse_ring(24.0, 37.5, rx, 4.2, 2.2, Color(INK, 0.55), 0.75)
	_ellipse_ring(24.0, 37.5, rx, 4.2, 1.2, GOLD, 0.8)
	for i: int in 5:
		var climb: float = _climb(f, n, i, 5)
		var x: float = 24.0 + (i - 2) * 6.5 + (_rnd(i) - 0.5) * 2.0
		var y: float = lerpf(40.0, 6.0, climb)
		var bright: float = sin(climb * PI)
		var col: Color = YELLOW if i % 2 == 0 else PALE_GREEN
		_line(Vector2(x, y), Vector2(x, y + 5.0), 1.2, col, bright)
		_put(int(x), int(y), HOT, bright)


func _blood_frenzy_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	var radius: float = lerpf(12.0, 21.0, p)
	_jagged_ring(24.0, 23.0, radius, 1.4, RED, 0.4, 1.0, 6.0, (1.0 - p) * 0.9)
	_ring(24.0, 23.0, radius - 2.0, 1.0, MAROON, (1.0 - p) * 0.8)
	_begin_ink_layer()
	for side: int in [-1, 1]:
		for j: int in 2:
			var height: float = 5.5 + 2.5 * sin(p * TAU + j * 2.0 + side)
			_flame(
				Vector2(24.0 + side * (9.5 + j * 5.0), 40.0 - j * 2.0),
				height, 4.4, 1.0, p * TAU + j
			)
	_commit_ink_layer(INK, 0.9)
	for i: int in 5:
		var climb: float = _climb(f, n, i, 5)
		var x: float = 24.0 + (_rnd(i + 11) - 0.5) * 26.0
		var col: Color = HOT if i % 2 == 0 else ORANGE
		_put(int(x), int(lerpf(38.0, 8.0, climb)), col, sin(climb * PI))


func _arcane_surge_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	var feet: float = 44.0
	_ellipse(32.0, feet, 24.5, 8.2, Color(PLUM_DEEP, 0.28))
	_ellipse_ring(32.0, feet, 26.0, 9.0, 2.4, Color(INK, 0.65), 0.9)
	_ellipse_ring(32.0, feet, 26.0, 9.0, 1.2, PURPLE, 0.95)
	_ellipse_ring(32.0, feet, 17.5, 6.0, 1.0, PALE_PURPLE, 0.75)
	for k: int in 12:
		var a: float = (k + p) * TAU / 12.0
		var at: Vector2 = Vector2(32.0 + cos(a) * 26.0, feet + sin(a) * 9.0)
		_put(int(at.x), int(at.y) - 2, WHITE if k % 3 == 0 else PALE_PURPLE)
	for i: int in 6:
		var climb: float = _climb(f, n, i, 6)
		var x: float = 32.0 + (_rnd(i + 5) - 0.5) * 38.0
		var col: Color = WHITE if i % 2 == 0 else PALE_PURPLE
		_star(x, lerpf(feet, 8.0, climb), 1.5, col, sin(climb * PI))


func _flame_brand_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	_ellipse_ring(24.0, 37.0, 16.0, 5.2, 2.2, Color(INK, 0.55), 0.8)
	_ellipse_ring(24.0, 37.0, 16.0, 5.2, 1.2, GOLD, 0.85)
	_begin_ink_layer()
	for k: int in 7:
		var a: float = k * TAU / 7.0
		var x: float = 24.0 + cos(a) * 14.0
		var base: float = 37.0 + sin(a) * 5.0
		var height: float = 6.5 + 2.0 * _rnd(k) + 2.5 * sin(p * TAU + k * 1.7)
		_flame(Vector2(x, base), height, 5.0, 1.0, p * TAU + k)
	_commit_ink_layer(INK, 0.85)
	for i: int in 6:
		var climb: float = _climb(f, n, i, 6)
		var x: float = 24.0 + (_rnd(i + 3) - 0.5) * 28.0
		var ember: Color = HOT if i % 3 == 0 else (YELLOW if i % 2 == 0 else ORANGE)
		_put(int(x), int(lerpf(34.0, 6.0, climb)), ember, sin(climb * PI))


func _riposte_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	_ring(24.0, 23.0, 17.5, 2.0, Color(INK, 0.45), 0.5)
	_ring(24.0, 23.0, 17.5, 1.0, SILVER, 0.5)
	for k: int in 8:
		var a: float = (k + p) * TAU / 8.0
		var at: Vector2 = _polar(24.0, 23.0, 17.5, a)
		_put(int(at.x), int(at.y), ICE_GLINT if k % 2 == 0 else WHITE)
	for k: int in 4:
		var twinkle: float = sin(p * TAU + k * 1.6)
		if twinkle > 0.15:
			var at: Vector2 = _polar(24.0, 23.0, 14.5, PI / 4.0 + k * PI / 2.0)
			_star(at.x, at.y, 1.2 + twinkle * 2.2, WHITE if k % 2 == 0 else CYAN)


func _vanish_aura(f: int, n: int) -> void:
	var p: float = f / float(n)
	_begin_ink_layer()
	for i: int in 5:
		var a: float = i * TAU / 5.0 + p * TAU
		var at: Vector2 = _polar(24.0, 24.0, 12.5, a)
		at.y = 24.0 + (at.y - 24.0) * 0.8
		_smoke_puff(at.x, at.y, 4.2, INK, PLUM_DEEP, VIOLET, 0.72)
	_commit_ink_layer(INK, 0.65)
