## Generates the Briarwood Ink & Brass UI theme sprites, core icons, accessory
## icons, backdrops, and Hub dais.
##
## Run with:
##   & $env:GODOT --headless --path . --script res://tools/build_ui_art.gd
## Then import new/updated PNGs:
##   & $env:GODOT --headless --path . --import
##
## Safe to re-run: every output PNG is overwritten deterministically.
extends SceneTree

const THEME_DIR: String = "res://assets/sprites/ui/theme"
const ICONS_DIR: String = "res://assets/sprites/ui/icons"
const ACCESSORIES_DIR: String = "res://assets/sprites/accessories"
const UI_DIR: String = "res://assets/sprites/ui"
const PROPS_DIR: String = "res://assets/sprites/props"

## Locked Briarwood Ink & Brass palette.
const P: Dictionary[String, Color] = {
	".": Color(0, 0, 0, 0),
	# Universal ink-plum outline & deep shadows
	"k": Color("181425"),
	"v": Color("121521"),
	# Hammered slate ramp
	"0": Color("1a1e2c"),
	"1": Color("222634"),
	"2": Color("2e3447"),
	"3": Color("414a63"),
	"4": Color("5a6682"),
	"5": Color("7d8ca8"),
	# Tarnished antique brass & gold ramp
	"b": Color("5c4120"),
	"B": Color("8f6a32"),
	"g": Color("c89b4b"),
	"G": Color("e8c46f"),
	"y": Color("fff0b3"),
	# Parchment & ivory
	"w": Color("f0e8d8"),
	"W": Color("d4c7ae"),
	"d": Color("9e917b"),
	# Leather & weathered timber
	"t": Color("3d2d2b"),
	"T": Color("634942"),
	"u": Color("8a685b"),
	# Moss & emerald
	"m": Color("223632"),
	"M": Color("3b5946"),
	"e": Color("5d8258"),
	"E": Color("88b574"),
	# Cyan / glass / wind
	"c": Color("2a6670"),
	"C": Color("4fa3a8"),
	"q": Color("8fe0d6"),
	"Q": Color("d9fff4"),
	# Crimson / ruby
	"r": Color("6b1d28"),
	"R": Color("b82937"),
	"f": Color("eb4b55"),
	"F": Color("ffadb3"),
	# Amethyst / violet
	"p": Color("4b2b6b"),
	"P": Color("884bc2"),
	"l": Color("c485ff"),
	"L": Color("f2dcff"),
	# Steel
	"s": Color("485469"),
	"S": Color("8091ab"),
	"i": Color("c5d4e8"),
	"I": Color("f0f5fc"),
	# Grayscale bands for ChestArt luminance ramp
	"x": Color("181818"),
	"X": Color("3c3c3c"),
	"z": Color("7c7c7c"),
	"Z": Color("b0b0b0"),
	"h": Color("dcdcdc"),
	"H": Color("ffffff"),
}


func _init() -> void:
	var ok: bool = true
	ok = _build_theme_slices() and ok
	ok = _build_ui_icons() and ok
	ok = _build_accessories() and ok
	ok = _build_dais() and ok
	ok = _build_backdrops() and ok
	quit(0 if ok else 1)


func _build_theme_slices() -> bool:
	var ok: bool = true
	ok = _save_grid(THEME_DIR.path_join("panel.png"), [
		".kkkkkkkkkkkkkk.",
		"kGggBggggggBggBk",
		"kgkB22222222Bkgk",
		"kgB2111111111Bgk",
		"kB211111111110Bk",
		"kg211111111110Bk",
		"kg211111111110Bk",
		"kg211111111110Bk",
		"kg211111111110Bk",
		"kg211111111110Bk",
		"kg211111111110Bk",
		"kB211111111110Bk",
		"kgB0000000000Bgk",
		"kgkB00000000Bkbk",
		"kBbbBbbbbbbBbbbk",
		".kkkkkkkkkkkkkk.",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("inset.png"), [
		".kkkkkkkkkkkkkk.",
		"kvvvvvvvvvvvvvvk",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv0000000000002k",
		"kv2222222222222k",
		".kkkkkkkkkkkkkk.",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("button_normal.png"), [
		".kkkkkkkkkkkkkk.",
		"kg333333333333gk",
		"kB222222222222Bk",
		"kB222222222222Bk",
		"kB222222222222Bk",
		"kB111111111111Bk",
		"kb000000000000bk",
		".kkkkkkkkkkkkkk.",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("button_hover.png"), [
		".kkkkkkkkkkkkkk.",
		"kGggggggggggggGk",
		"kg333333333333gk",
		"kg333333333333gk",
		"kg222222222222gk",
		"kg222222222222gk",
		"kBbbbbbbbbbbbbBk",
		".kkkkkkkkkkkkkk.",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("button_pressed.png"), [
		".kkkkkkkkkkkkkk.",
		"kBvvvvvvvvvvvvBk",
		"kB000000000000Bk",
		"kB111111111111Bk",
		"kB111111111111Bk",
		"kB111111111111Bk",
		"kg222222222222gk",
		".kkkkkkkkkkkkkk.",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("button_disabled.png"), [
		".kkkkkkkkkkkkkk.",
		"k22222222222222k",
		"k20000000000002k",
		"k20000000000002k",
		"k20000000000002k",
		"k20000000000002k",
		"k11111111111111k",
		".kkkkkkkkkkkkkk.",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("focus.png"), [
		"yGG..GGy",
		"Gkk..kkG",
		"Gk....kG",
		"........",
		"........",
		"Gk....kG",
		"Gkk..kkG",
		"yGG..GGy",
	]) and ok

	ok = _save_grid(THEME_DIR.path_join("arrow_left.png"), [
		"................",
		"................",
		".......kk.......",
		"......kGk.......",
		".....kGGk.......",
		"....kGGgk.......",
		"...kGGggkkkkkk..",
		"..kGGgggggggggk.",
		"..kGgggggggggBk.",
		"...kggBBkkkkkk..",
		"....kggBk.......",
		".....kgBk.......",
		"......kBk.......",
		".......kk.......",
		"................",
		"................",
	]) and ok
	return ok


func _build_ui_icons() -> bool:
	var ok: bool = true
	ok = _save_grid(ICONS_DIR.path_join("gold_coin.png"), [
		"..kkk..",
		".kyGGk.",
		"kyGgGBk",
		"kGGgGBk",
		"kGgGBBk",
		".kBBbk.",
		"..kkk..",
	]) and ok

	ok = _save_grid(ICONS_DIR.path_join("scroll.png"), [
		"................",
		"....kkkkkkk.....",
		"...kGggBgggkk...",
		"..kGwwwwwWddBk..",
		"..kGwwWwwWddBk..",
		"...kWwwwwWddk...",
		"...kWwwrkWddk...",
		"...kWwrfRWddk...",
		"...kWwrRRWddk...",
		"...kWwwrrWddk...",
		"...kWwwWWdddk...",
		"..kGwwWWWdddBk..",
		"..kBgggggBBbBk..",
		"...kkkkkkkkkk...",
		"................",
		"................",
	]) and ok

	# 32x16 chest sheet: closed (0..15) and open (16..31) in grayscale bands for ChestArt.
	var closed: Array[String] = [
		"................",
		"................",
		"................",
		"...xxxxxxxxxx...",
		"..xZhhZZZZhhZx..",
		".xZzhHzzzzHhzzx.",
		".xZzhZzzzzZhzZx.",
		".xxxxxxxxxxxxxx.",
		".xZzhZxHHxZhzXx.",
		".xZzhZxhhxZhzXx.",
		".xzzhZxxxxZhzXx.",
		".xzzhZzzzzZhzXx.",
		".xXXhZZZZZZhXXx.",
		"..xxxxxxxxxxxx..",
		"................",
		"................",
	]
	var opened: Array[String] = [
		"................",
		"..xxxxxxxxxxxx..",
		".xZhhZZZZZZhhZx.",
		".xZzhHzzzzHhzzx.",
		".xXXhXXXXXXhXXx.",
		".xXxHhhhhhHXxXx.",
		".xXxhHHHHHhxXXx.",
		".xxxxxxxxxxxxxx.",
		".xZzhZxHHxZhzXx.",
		".xZzhZxhhxZhzXx.",
		".xzzhZxxxxZhzXx.",
		".xzzhZzzzzZhzXx.",
		".xXXhZZZZZZhXXx.",
		"..xxxxxxxxxxxx..",
		"................",
		"................",
	]
	var combined: Array[String] = []
	for y: int in 16:
		combined.append(closed[y] + opened[y])
	ok = _save_grid(ICONS_DIR.path_join("treasure_chest.png"), combined) and ok
	return ok


func _build_accessories() -> bool:
	var ok: bool = true
	ok = _save_grid(ACCESSORIES_DIR.path_join("amber_magnet.png"), [
		"................",
		"..kk........kk..",
		".kyGk......kyGk.",
		".kGGk......kGGk.",
		".kggk......kggk.",
		".kBBk......kBBk.",
		".k34k......k34k.",
		".k23k......k23k.",
		".k23k......k23k.",
		".k23kk....kk23k.",
		"..k233kkkk332k..",
		"..k1233333321k..",
		"...k12222221k...",
		"....kk1111kk....",
		"......kkkk......",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("amethyst_charm.png"), [
		"................",
		"......kkkk......",
		".....kGggBk.....",
		".....kgkkBk.....",
		"......kGgk......",
		".....kGLPgk.....",
		"....kGLllPgk....",
		"...kGLllPPBgk...",
		"...kGlPPppBgk...",
		"....kGPppBgk....",
		".....kGpBBk.....",
		"......kBBk......",
		".......kk.......",
		"................",
		"................",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("brass_hourglass.png"), [
		"................",
		"...kkkkkkkkkk...",
		"..kGggggggggBk..",
		"...kBbbbbbbBk...",
		"....kBqqCBk.....",
		"....kBqGCBk.....",
		".....kGGCk......",
		"......kGk.......",
		"......kGk.......",
		".....kqgCk......",
		"....kBqggBk.....",
		"....kBgGGBk.....",
		"...kGggggggBk...",
		"..kBbbbbbbbbBk..",
		"...kkkkkkkkkk...",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("coin_purse.png"), [
		"................",
		".....kk.kkk.....",
		"....kyGkGggk....",
		"....kGGkggBk....",
		"....kkTkkBkk....",
		"....kGggggBk....",
		"...kTuuTTTtTk...",
		"..kTuuuTTTTttK..".replace("K", "k"),
		"..kTuuTTTTtttK..".replace("K", "k"),
		"..kTuTTTTttttK..".replace("K", "k"),
		"..kTTTTTtttttk..",
		"..kTTTTttttttk..",
		"...kTTttttttk...",
		"....kkkkkkkk....",
		"................",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("foragers_satchel.png"), [
		"................",
		".....kkkkkk.....",
		"....kTuuuuTk....",
		"...kTk....kTk...",
		"..kkTkkkkkkTkk..",
		".kMeEMMeeMMMeMk.",
		".kMEeMMeeMMMmmk.",
		".kMeeMMGGMMmmmk.",
		".kMeeMGBBgMmmmk.",
		".kTMmMMBBMMmMTk.",
		".kTmmMMMMMMmmTk.",
		".kTmmmMMMMmmmTk.",
		"..kTTmmmmmmTTk..",
		"...kkkkkkkkkk...",
		"................",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("lucky_die.png"), [
		"................",
		"......kkkk......",
		"....kkwwwWkk....",
		"...kwwkWWkddk...",
		"..kwwkWWWWkddk..",
		".kwwkWWGGWWkddk.",
		".kwkWWGyyGWWkdk.",
		".kWkkWWGGWWkkdk.",
		".kWWkWWWWWWkddk.",
		".kWWWkWWWWkdddk.",
		"..kWWkkWWkkddk..",
		"...kWdkWWkddk...",
		"....kkddddkk....",
		"......kkkk......",
		"................",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("quick_feather.png"), [
		"................",
		"..........kkkk..",
		"........kkQQqqk.",
		".......kQqqqCCk.",
		"......kQqqgCCck.",
		".....kqqqgCCck..",
		"....kqqqgCCck...",
		"....kqqgCCck....",
		"...kqqgCCck.....",
		"...kqgCCck......",
		"...kgCCck.......",
		"..kyGkck........",
		"..kGk.k.........",
		".kBk............",
		".kk.............",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("ruby_pendant.png"), [
		"................",
		"......kkkk......",
		".....kGggBk.....",
		".....kgkkBk.....",
		".....kGggBk.....",
		"....kGFFfRBk....",
		"...kGFffRRRBk...",
		"...kGffRRrrBk...",
		"...kGfRRrrrBk...",
		"....kGRrrrBk....",
		"....kGgrrBBk....",
		".....kGggBk.....",
		"......kBBk......",
		".......kk.......",
		"................",
		"................",
	]) and ok

	ok = _save_grid(ACCESSORIES_DIR.path_join("steel_star.png"), [
		"................",
		".......kk.......",
		"......kIik......",
		"......kISk......",
		".....kIiSSk.....",
		"....kIiSSssk....",
		".kkkkkSggSkkkkk.",
		"kIIiiSgGGgSsssk.",
		"kSSssSgBBgSsssk.",
		".kkkkkSBBSkkkkk.",
		"....kIiSSssk....",
		".....kISssk.....",
		"......kSsk......",
		"......ksk.......",
		".......kk.......",
		"................",
	]) and ok
	return ok


## 44x14 carved mossy stone pedestal for the hero dais.
func _build_dais() -> bool:
	var img: Image = Image.create_empty(44, 14, false, Image.FORMAT_RGBA8)
	var ink: Color = P["k"]
	var top_lit: Color = Color("6e7d99")
	var top_mid: Color = Color("525e78")
	var top_dim: Color = Color("3c455c")
	var face_lit: Color = Color("3b4459")
	var face_mid: Color = Color("2b3142")
	var face_dim: Color = Color("1f2332")
	var moss_lit: Color = P["e"]
	var moss_mid: Color = P["M"]
	var moss_dim: Color = P["m"]
	var brass: Color = P["g"]
	var brass_dim: Color = P["B"]

	var cx: float = 21.5
	# Stone plinth base (rows 5..12)
	for y: int in range(5, 13):
		var half_w: int = 20 if y < 11 else 21
		for x: int in range(int(cx) - half_w, int(cx) + half_w + 2):
			if x < 0 or x >= 44:
				continue
			var edge: bool = (
				x == int(cx) - half_w or x == int(cx) + half_w + 1 or y == 12
			)
			if edge:
				img.set_pixel(x, y, ink)
			else:
				var col: Color = face_mid
				if y == 6:
					col = face_lit
				elif y >= 10:
					col = face_dim
				# Vertical ashlar block seams
				if (x == 10 or x == 33) and y > 6 and y < 11:
					col = face_dim
				elif (x == 11 or x == 34) and y > 6 and y < 11:
					col = face_lit
				img.set_pixel(x, y, col)

	# Elliptical top stone slab (rows 0..6)
	for y: int in range(0, 7):
		for x: int in 44:
			var dx: float = (float(x) - cx) / 20.5
			var dy: float = (float(y) - 3.0) / 3.1
			var d: float = dx * dx + dy * dy
			if d <= 1.0:
				if d > 0.80:
					img.set_pixel(x, y, ink)
				elif y <= 2:
					img.set_pixel(x, y, top_lit if x < 28 else top_mid)
				elif y <= 4:
					img.set_pixel(x, y, top_mid)
				else:
					img.set_pixel(x, y, top_dim)

	# Carved brass/stone briar crest in the front center
	for p: Vector2i in [
		Vector2i(21, 7), Vector2i(22, 7),
		Vector2i(20, 8), Vector2i(21, 8), Vector2i(22, 8), Vector2i(23, 8),
		Vector2i(21, 9), Vector2i(22, 9),
		Vector2i(21, 10), Vector2i(22, 10),
	]:
		img.set_pixel(p.x, p.y, brass if p.y <= 8 else brass_dim)

	# Hanging moss tufts along left and right rim
	var moss_spots: Array[Array] = [
		[6, 5, 4, 3],
		[13, 6, 3, 2],
		[29, 6, 4, 2],
		[35, 5, 4, 3],
	]
	for spot: Array in moss_spots:
		var sx: int = spot[0]
		var sy: int = spot[1]
		var sw: int = spot[2]
		var sh: int = spot[3]
		for dy: int in sh:
			for dx: int in sw:
				if dy == sh - 1 and (dx == 0 or dx == sw - 1):
					continue
				var c: Color = moss_lit if dy == 0 else (moss_mid if dy == 1 else moss_dim)
				img.set_pixel(sx + dx, sy + dy, c)

	return _save_png(img, PROPS_DIR.path_join("hero_dais.png"))


func _build_backdrops() -> bool:
	var ok: bool = true
	ok = _build_hub_backdrop() and ok
	ok = _build_hub_alcove() and ok
	ok = _build_store_fitting_room() and ok
	ok = _build_gacha_backdrop() and ok
	return ok


## 320x180 dark hammered-slate stone hall backdrop for Hub and Store.
func _build_hub_backdrop() -> bool:
	var w: int = 320
	var h: int = 180
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var mortar: Color = Color("141722")
	var stones: Array[Color] = [
		Color("1b1f2d"),
		Color("1f2434"),
		Color("23293a"),
		Color("272e41"),
	]
	var hilite: Color = Color("2f364c")
	var shadow: Color = Color("171b27")
	var moss_dark: Color = Color("1f332e")
	var moss_mid: Color = Color("2d473b")

	var row_h: int = 12
	var brick_w: int = 24
	for y: int in h:
		var row: int = y / row_h
		var ry: int = y % row_h
		var offset: int = (row % 2) * (brick_w / 2)
		for x: int in w:
			var bx: int = (x + offset) / brick_w
			var rx: int = (x + offset) % brick_w
			var col: Color
			if ry == 0 or rx == 0:
				col = mortar
			else:
				var hval: int = _hash(bx, row, 17)
				col = stones[hval % stones.size()]
				if ry == 1 and rx > 1 and rx < brick_w - 1:
					col = col.lerp(hilite, 0.55)
				elif ry == row_h - 1 or rx == brick_w - 1:
					col = col.lerp(shadow, 0.65)
				# Subtle weathered stone grain
				if _hash(x, y, 31) % 23 == 0:
					col = col.lerp(shadow, 0.45)

			# Subtle vertical stone pilasters near edges
			if x < 14 or x >= w - 14:
				col = col.darkened(0.22)
				if x == 13 or x == w - 14:
					col = mortar

			# Soft edge vignette
			var vx: float = absf((float(x) / float(w)) * 2.0 - 1.0)
			var vy: float = absf((float(y) / float(h)) * 2.0 - 1.0)
			var vig: float = clampf((vx * vx * 0.45 + vy * vy * 0.55) - 0.15, 0.0, 0.55)
			col = col.lerp(Color("0f111c"), vig)
			img.set_pixel(x, y, col)

	# Subtle moss tufts tucked into upper masonry seams
	for i: int in 28:
		var mx: int = (_hash(i, 3, 91) % (w - 24)) + 12
		var my: int = (_hash(i, 7, 91) % 6) * row_h
		var mw: int = 4 + (_hash(i, 11, 91) % 6)
		var mh: int = 2 + (_hash(i, 13, 91) % 3)
		for dy: int in mh:
			for dx: int in mw:
				if dy == mh - 1 and (dx == 0 or dx == mw - 1):
					continue
				if mx + dx < w and my + dy < h:
					img.set_pixel(mx + dx, my + dy, moss_mid if dy == 0 else moss_dark)

	return _save_png(img, UI_DIR.path_join("hub_backdrop.png"))


## 152x152 lantern-lit arched stone alcove behind the hero in the Hub.
func _build_hub_alcove() -> bool:
	var w: int = 152
	var h: int = 152
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var cx: float = float(w) * 0.5
	var arch_cy: float = 54.0
	var arch_rx: float = 58.0
	var arch_ry: float = 46.0
	var lantern_l: Vector2 = Vector2(22.0, 56.0)
	var lantern_r: Vector2 = Vector2(129.0, 56.0)

	var ink: Color = P["k"]
	var warm_glow: Color = Color("e8a64a")
	for y: int in h:
		for x: int in w:
			var in_arch: bool = false
			var on_rim: bool = false
			if y >= int(arch_cy):
				var dx: float = absf(float(x) - cx)
				in_arch = dx <= arch_rx
				on_rim = dx > arch_rx - 7.0 and dx <= arch_rx + 3.0
			else:
				var nx: float = (float(x) - cx) / arch_rx
				var ny: float = (float(y) - arch_cy) / arch_ry
				var d: float = nx * nx + ny * ny
				in_arch = d <= 1.0
				on_rim = d > 0.78 and d <= 1.12

			var row: int = y / 10
			var ry: int = y % 10
			var bx: int = (x + (row % 2) * 9) / 18
			var rx: int = (x + (row % 2) * 9) % 18
			var col: Color
			if on_rim:
				var stone_var: int = _hash(x / 6, y / 6, 41) % 3
				col = [Color("32394e"), Color("3c455c"), Color("48536e")][stone_var]
				if ry == 0 or rx == 0:
					col = ink
			elif in_arch:
				# Deep interior stone backing
				if ry == 0 or rx == 0:
					col = Color("131622")
				else:
					var sv: int = _hash(bx, row, 53) % 3
					col = [Color("1a1e2c"), Color("1f2435"), Color("242a3d")][sv]
					if ry == 1:
						col = col.lightened(0.08)
				# Warm lantern light pool inside the alcove
				var dl: float = Vector2(float(x), float(y)).distance_to(lantern_l)
				var dr: float = Vector2(float(x), float(y)).distance_to(lantern_r)
				var glow: float = maxf(
					clampf(1.0 - dl / 52.0, 0.0, 1.0),
					clampf(1.0 - dr / 52.0, 0.0, 1.0)
				)
				# Quantize glow into 4 clean pixel bands for crispness
				glow = floorf(glow * 4.0) / 4.0
				col = col.lerp(warm_glow, glow * 0.36)
				# Soft center halo behind hero dais
				var dc: float = Vector2(float(x) - cx, (float(y) - 86.0) * 1.15).length()
				var halo: float = floorf(clampf(1.0 - dc / 54.0, 0.0, 1.0) * 3.0) / 3.0
				col = col.lerp(Color("4a4552"), halo * 0.25)
			else:
				# Outer spandrel stonework
				if ry == 0 or rx == 0:
					col = Color("12141f")
				else:
					col = Color("181c29") if (_hash(bx, row, 71) % 2 == 0) else Color("1d2232")

			# Dark floor fade near bottom
			if y > 118:
				var fy: float = clampf(float(y - 118) / 34.0, 0.0, 1.0)
				col = col.lerp(Color("141724"), fy * 0.7)
			img.set_pixel(x, y, col)

	# Draw twin hanging brass wall sconces
	_draw_sconce(img, 22, 50)
	_draw_sconce(img, 129, 50)

	# Draping moss vines along upper arch keystone
	var vines: Array[Array] = [
		[62, 10, 8], [72, 8, 12], [80, 9, 9], [89, 12, 7], [53, 14, 6],
	]
	for vine: Array in vines:
		var vx: int = vine[0]
		var vy: int = vine[1]
		var vlen: int = vine[2]
		for i: int in vlen:
			var sway: int = 1 if (i / 3) % 2 == 1 else 0
			img.set_pixel(vx + sway, vy + i, P["M"] if i % 2 == 0 else P["m"])
			if i % 3 == 0:
				img.set_pixel(vx + sway + 1, vy + i, P["e"])

	return _save_png(img, UI_DIR.path_join("hub_alcove.png"))


func _draw_sconce(img: Image, cx: int, top_y: int) -> void:
	var sprite: Array[String] = [
		"..kkk..",
		".kBggk.",
		"kBgggBk",
		"kkyGyk.",
		"kkGyykk",
		"kkyGyk.",
		"kBgggBk",
		".kBBBk.",
		"..kkk..",
	]
	for dy: int in sprite.size():
		var row: String = sprite[dy]
		for dx: int in row.length():
			var ch: String = row[dx]
			if ch == ".":
				continue
			var px: int = cx - 3 + dx
			var py: int = top_y + dy
			if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
				img.set_pixel(px, py, P[ch])


## 104x80 dark-slate fitting room with brass-framed mirror and deep crimson drapes.
func _build_store_fitting_room() -> bool:
	var w: int = 104
	var h: int = 80
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var ink: Color = P["k"]

	# Slate wall & dark timber floor
	for y: int in h:
		for x: int in w:
			var col: Color
			if y < 60:
				var row: int = y / 10
				var bx: int = (x + (row % 2) * 8) / 16
				if y % 10 == 0 or (x + (row % 2) * 8) % 16 == 0:
					col = Color("141724")
				else:
					col = Color("202536") if _hash(bx, row, 19) % 2 == 0 else Color("262c3f")
			elif y == 60:
				col = ink
			else:
				var plank: int = (y - 61) / 4
				col = Color("2e272a") if plank % 2 == 0 else Color("382f32")
				if (y - 61) % 4 == 0:
					col = Color("1b1720")
			img.set_pixel(x, y, col)

	# Arched brass-framed mirror (center x=52, y=6..59)
	for y: int in range(5, 60):
		for x: int in range(30, 74):
			var inside: bool = false
			var border: bool = false
			if y >= 22:
				var dx: int = absi(x - 52)
				inside = dx <= 17
				border = dx >= 18 and dx <= 20
			else:
				var nx: float = float(x - 52) / 17.5
				var ny: float = float(y - 22) / 14.0
				var d: float = nx * nx + ny * ny
				inside = d <= 1.0
				border = d > 1.0 and d <= 1.38
			if y == 58 or y == 59:
				if absi(x - 52) <= 20:
					img.set_pixel(x, y, P["B"] if y == 58 else ink)
			elif border:
				var is_outer: bool = (
					(y >= 22 and absi(x - 52) == 20)
					or (y < 22 and (pow(float(x - 52) / 17.5, 2) + pow(float(y - 22) / 14.0, 2)) > 1.24)
				)
				img.set_pixel(x, y, ink if is_outer else (P["G"] if x < 52 else P["g"]))
			elif inside:
				var glint: int = (x + y) % 17
				var glass: Color = Color("394b59")
				if glint == 2 or glint == 3:
					glass = Color("4e6475")
				elif x < 39 or y < 14:
					glass = Color("2f3e4b")
				img.set_pixel(x, y, glass)

	# Dark rug under the mirror
	for y: int in range(63, 77):
		var half: int = 16 + (y - 63) / 2
		for x: int in range(52 - half, 52 + half + 1):
			var edge: bool = (x == 52 - half or x == 52 + half or y == 63 or y == 76)
			if edge:
				img.set_pixel(x, y, P["B"])
			else:
				img.set_pixel(x, y, Color("4a202c") if y % 2 == 0 else Color("3e1a25"))

	# Velvet curtains left and right with tarnished brass tiebacks
	for side: int in [-1, 1]:
		for y: int in range(0, 60):
			var width: int = 24
			if y >= 24 and y <= 40:
				var pull: float = sin(float(y - 24) / 16.0 * PI)
				width = 24 - int(roundf(pull * 9.0))
			elif y > 40:
				width = 20 + (y - 40) / 5
			for i: int in width:
				var x: int = i if side == -1 else (w - 1 - i)
				var fold: int = (i + y / 10) % 6
				var c: Color = Color("471c28")
				if fold == 1 or fold == 2:
					c = Color("6b2a3a")
				elif fold == 3:
					c = Color("873748")
				if i == width - 1:
					c = ink
				img.set_pixel(x, y, c)
		# Brass tieback band at y=31..34
		for y: int in range(31, 35):
			for i: int in 16:
				var x: int = i if side == -1 else (w - 1 - i)
				img.set_pixel(x, y, P["G"] if y == 31 else (P["g"] if y < 34 else P["B"]))

	# Top pelmet bar
	for y: int in 3:
		for x: int in w:
			img.set_pixel(x, y, P["1"] if y == 0 else (P["B"] if y == 1 else ink))

	return _save_png(img, UI_DIR.path_join("store_fitting_room.png"))


## 320x180 twilight-slate & antique-brass vault backdrop for the Gacha / Forge.
func _build_gacha_backdrop() -> bool:
	var w: int = 320
	var h: int = 180
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var cx: float = float(w) * 0.5
	var ink: Color = P["k"]

	for y: int in h:
		for x: int in w:
			# Subtle diamond-embossed twilight stone wall
			var d1: int = posmod(x + y, 16)
			var d2: int = posmod(x - y, 16)
			var is_line: bool = (d1 == 0 or d2 == 0)
			var col: Color = Color("181b2a") if is_line else Color("1f2336")
			if (x / 16 + y / 16) % 2 == 0 and not is_line:
				col = Color("23273d")

			# Soft radial center lift and dark edge vignette
			var dx: float = (float(x) - cx) / 160.0
			var dy: float = (float(y) - 96.0) / 95.0
			var dist: float = sqrt(dx * dx + dy * dy)
			col = col.lerp(Color("11131f"), clampf(dist * 0.55, 0.0, 0.65))

			# Central slate & brass vault archway framing the machine
			var on_arch: bool = false
			var is_brass_inlay: bool = false
			var arch_w: float = 96.0
			var arch_top: float = 52.0
			if y >= int(arch_top):
				var ax: float = absf(float(x) - cx)
				on_arch = ax >= arch_w - 14.0 and ax <= arch_w
				is_brass_inlay = ax >= arch_w - 8.0 and ax <= arch_w - 6.0
			else:
				var nx: float = (float(x) - cx) / arch_w
				var ny: float = (float(y) - arch_top) / 42.0
				var r: float = sqrt(nx * nx + ny * ny)
				on_arch = r >= 0.84 and r <= 1.0
				is_brass_inlay = r >= 0.90 and r <= 0.93

			if on_arch:
				if is_brass_inlay:
					col = P["g"] if y < 60 else P["B"]
				else:
					col = Color("2b3045") if (x + y) % 2 == 0 else Color("25293d")
				var is_edge: bool = (
					y >= int(arch_top)
					and (absi(x - int(cx)) == int(arch_w) or absi(x - int(cx)) == int(arch_w) - 14)
				)
				if is_edge:
					col = ink
			img.set_pixel(x, y, col)

	# Subtle brass star motes along outer flanks
	var stars: Array[Vector2i] = [
		Vector2i(24, 34), Vector2i(42, 68), Vector2i(28, 122), Vector2i(46, 152),
		Vector2i(295, 34), Vector2i(277, 68), Vector2i(291, 122), Vector2i(273, 152),
		Vector2i(102, 42), Vector2i(218, 42),
	]
	for s: Vector2i in stars:
		img.set_pixel(s.x, s.y, P["y"])
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			img.set_pixel(s.x + off.x, s.y + off.y, P["g"])
		for off: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
			img.set_pixel(s.x + off.x, s.y + off.y, P["B"])

	return _save_png(img, UI_DIR.path_join("gacha_backdrop.png"))


func _save_grid(path: String, rows: Array[String]) -> bool:
	var h: int = rows.size()
	var w: int = rows[0].length()
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		var line: String = rows[y]
		if line.length() != w:
			push_error("build_ui_art: row %d width mismatch in %s" % [y, path])
			return false
		for x: int in w:
			var ch: String = line[x]
			if not P.has(ch):
				push_error("build_ui_art: unknown palette key '%s' in %s" % [ch, path])
				return false
			img.set_pixel(x, y, P[ch])
	return _save_png(img, path)


func _save_png(img: Image, path: String) -> bool:
	var global_path: String = ProjectSettings.globalize_path(path)
	var dir_path: String = global_path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(dir_path) != OK:
		push_error("build_ui_art: cannot create directory %s" % dir_path)
		return false
	var err: Error = img.save_png(global_path)
	if err != OK:
		push_error("build_ui_art: failed saving %s (%d)" % [path, err])
		return false
	print("wrote %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	return true


static func _hash(a: int, b: int, seed_val: int) -> int:
	var n: int = (a * 374761393 + b * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return n ^ (n >> 16)
