extends SceneTree
## Generates the meadow arena: its TileSet and its scene.
##
## Run with:
##   godot --headless --path . --script res://tools/build_arena_map.gd
##
## The map is not hand-painted. Every tile comes from the constants below and
## SEED, so the same inputs always give the same map, and a change to the arena
## shows up as a readable diff here instead of an opaque tile_map_data blob.
## Hand edits to the generated scene are overwritten by the next run.
##
## Briarwood tiles are drawn at 32x32 and rendered at 1x beside the hero.
## Positions and sizes below are in cells unless named otherwise.
##
## The scene is a y-sorted root holding the Ground and Decor layers, which sit
## below everything, a y-sorted Trees layer, and Bounds, one wall per side
## outside the playable field. Each tree is anchored at its trunk, so whatever
## stands below a trunk is drawn in front of that tree and anything above it
## passes behind.
##
## Safe to re-run: both files are rebuilt from scratch and keep their uids.

enum Source { FLOOR, NATURE, DETAIL }

const TILESET_PATH: String = "res://resources/arena/meadow_tileset.tres"
const SCENE_PATH: String = "res://scenes/arena/meadow.tscn"
const TEXTURES: Dictionary[Source, String] = {
	Source.FLOOR: "res://assets/sprites/arena/briarwood/ground.png",
	Source.NATURE: "res://assets/sprites/arena/briarwood/canopy.png",
	Source.DETAIL: "res://assets/sprites/arena/briarwood/decor.png",
}

const TILE: int = 32
## The ground the hero can stand on.
const FIELD: Vector2i = Vector2i(48, 27)
## Depth of the tree line around FIELD. The map is FIELD plus this on every side.
const BORDER: int = 4
## Rows of open grass between FIELD's bottom edge and the first trunks there.
## The trees on that side are drawn in front of the hero, so their canopies
## reach up over the hero's feet; this keeps them from hiding the whole hero.
const BOTTOM_SETBACK: int = 1
const SEED: int = 20261006

const GRASS: Array[Dictionary] = [
	{"at": Vector2i(0, 0), "weight": 20},
	{"at": Vector2i(1, 0), "weight": 10},
	{"at": Vector2i(2, 0), "weight": 8},
	{"at": Vector2i(3, 0), "weight": 7},
	{"at": Vector2i(4, 0), "weight": 7},
]
## Darker shaded forest-floor grass laid under the surrounding pine tree border.
const SHADE_GRASS: Array[Dictionary] = [
	{"at": Vector2i(5, 0), "weight": 12},
	{"at": Vector2i(6, 0), "weight": 8},
	{"at": Vector2i(7, 0), "weight": 6},
]

## Three-cell strips in the atlas: straight, one cell east, and one cell west.
const TRAIL_WIDTH: int = 3
const TRAIL_HEAD: int = 27
const TRAIL_BENDS: Dictionary[int, int] = {
	6: -1, 7: -1, 8: -1, 10: -1, 12: 1, 13: 1, 14: 1, 16: 1, 17: 1,
	19: 1, 21: -1, 22: -1, 24: -1, 26: -1, 28: 1, 30: -1,
}
const GATE: Vector2i = Vector2i(0, 3)
const GATE_SIZE: Vector2i = Vector2i(5, 4)
const GATE_BASE: int = 116
const GATE_ROW: int = BORDER - 1

## `base` is the trunk's row in the tile's own pixels; the tile is drawn so that
## row sits on its cell. `radius` is how close, in cells, another trunk may be.
const TREES: Array[Dictionary] = [
	{"at": Vector2i(0, 0), "size": Vector2i(2, 2), "base": 56, "radius": 0.38, "weight": 6},
	{"at": Vector2i(2, 0), "size": Vector2i(2, 2), "base": 56, "radius": 0.38, "weight": 5},
	{"at": Vector2i(4, 0), "size": Vector2i(4, 3), "base": 85, "radius": 0.78, "weight": 4},
]

## Chunky weathered blue-slate mossy boulders & rocky outcrops nestled along
## the clearing perimeter and flanking the northern ruined archway.
const BOULDERS: Array[Dictionary] = [
	{"at": Vector2i(0, 7), "size": Vector2i(2, 2), "base": 55, "weight": 5},
	{"at": Vector2i(2, 7), "size": Vector2i(3, 2), "base": 55, "weight": 4},
	{"at": Vector2i(5, 3), "size": Vector2i(2, 3), "base": 85, "weight": 2},
]

## Foliage tufts, clover, mossy stones, and fallen leaves. None collide.
const DECOR: Array[Dictionary] = [
	{"at": Vector2i(0, 0), "weight": 6},
	{"at": Vector2i(1, 0), "weight": 5},
	{"at": Vector2i(2, 0), "weight": 4},
	{"at": Vector2i(3, 0), "weight": 3},
	{"at": Vector2i(4, 0), "weight": 3},
	{"at": Vector2i(5, 0), "weight": 2},
]
const DECOR_CHANCE: float = 0.20

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = SEED

	var tile_set: TileSet = _build_tile_set()
	if tile_set == null or not _save(tile_set, TILESET_PATH):
		quit(1)
		return
	# Reload so the scene refers to the saved file instead of embedding a copy.
	tile_set = ResourceLoader.load(TILESET_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)

	var arena: ArenaMap = _build_arena(tile_set)
	var scene: PackedScene = PackedScene.new()
	var error: Error = scene.pack(arena)
	arena.free()
	if error != OK:
		push_error("build_arena_map: packing the scene failed (%d)" % error)
		quit(1)
		return
	if not _save(scene, SCENE_PATH):
		quit(1)
		return
	quit(0)


func _build_tile_set() -> TileSet:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)

	var atlases: Dictionary = {}
	for source: Source in TEXTURES:
		var path: String = TEXTURES[source]
		if not ResourceLoader.exists(path):
			push_error("build_arena_map: missing texture %s; run --import first" % path)
			return null
		var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
		atlas.texture = load(path)
		atlas.texture_region_size = Vector2i(TILE, TILE)
		tile_set.add_source(atlas, source)
		atlases[source] = atlas

	var floor_atlas: TileSetAtlasSource = atlases[Source.FLOOR]
	for grass: Dictionary in GRASS:
		floor_atlas.create_tile(grass["at"])
	for shade: Dictionary in SHADE_GRASS:
		floor_atlas.create_tile(shade["at"])
	for y in range(1, 3):
		for x in TRAIL_WIDTH * 3:
			floor_atlas.create_tile(Vector2i(x, y))

	var nature_atlas: TileSetAtlasSource = atlases[Source.NATURE]
	for tree: Dictionary in TREES:
		_create_rooted_tile(nature_atlas, tree["at"], tree["size"], tree["base"])
	for boulder: Dictionary in BOULDERS:
		_create_rooted_tile(nature_atlas, boulder["at"], boulder["size"], boulder["base"])
	_create_rooted_tile(nature_atlas, GATE, GATE_SIZE, GATE_BASE)

	var detail_atlas: TileSetAtlasSource = atlases[Source.DETAIL]
	for decor: Dictionary in DECOR:
		detail_atlas.create_tile(decor["at"])

	return tile_set


func _create_rooted_tile(
	atlas: TileSetAtlasSource, at: Vector2i, size: Vector2i, base: int
) -> void:
	atlas.create_tile(at, size)
	# Align the prop's base with its cell center, so tree depth matches the hero.
	atlas.get_tile_data(at, 0).texture_origin = Vector2i(0, base - size.y * TILE / 2)


func _build_arena(tile_set: TileSet) -> ArenaMap:
	var arena: ArenaMap = ArenaMap.new()
	arena.name = &"Meadow"
	arena.y_sort_enabled = true

	var cell: float = float(TILE)
	var map: Vector2i = FIELD + Vector2i(BORDER, BORDER) * 2
	arena.map_rect = Rect2(Vector2.ZERO, Vector2(map) * cell)
	arena.playable_rect = Rect2(Vector2(BORDER, BORDER) * cell, Vector2(FIELD) * cell)

	var ground: TileMapLayer = _add_layer(arena, &"Ground", tile_set, -2)
	var decor: TileMapLayer = _add_layer(arena, &"Decor", tile_set, -1)
	var trees: TileMapLayer = _add_layer(arena, &"Trees", tile_set, 0)
	trees.y_sort_enabled = true

	var trail: Dictionary[Vector2i, bool] = _paint_ground(ground, map)
	_paint_decor(decor, map, trail)
	_plant_trees(trees, map)
	_place_boulders(trees, map)
	trees.set_cell(Vector2i(TRAIL_HEAD + 1, GATE_ROW), Source.NATURE, GATE)
	_add_bounds(arena)
	return arena


func _add_layer(
	arena: ArenaMap, layer_name: StringName, tile_set: TileSet, z: int
) -> TileMapLayer:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.z_index = z
	arena.add_child(layer)
	layer.owner = arena
	return layer


func _paint_ground(ground: TileMapLayer, map: Vector2i) -> Dictionary[Vector2i, bool]:
	var clearing: Rect2i = Rect2i(Vector2i(BORDER, BORDER), FIELD)
	var deep_border: Rect2i = Rect2i(Vector2i(BORDER - 1, BORDER - 1), FIELD + Vector2i(2, 2))
	var start: int = TRAIL_HEAD
	var trail: Dictionary[Vector2i, bool] = {}
	for y in map.y:
		var bend: int = TRAIL_BENDS.get(y, 0)
		var strip: int = posmod(bend, 3) * TRAIL_WIDTH
		var left: int = mini(start, start + bend)
		var atlas_row: int = _rng.randi_range(1, 2)
		for x in map.x:
			var at: Vector2i = Vector2i(x, y)
			if y >= GATE_ROW and x >= left and x < left + TRAIL_WIDTH:
				ground.set_cell(at, Source.FLOOR, Vector2i(strip + x - left, atlas_row))
				trail[at] = true
			elif not deep_border.has_point(at):
				ground.set_cell(at, Source.FLOOR, _pick(SHADE_GRASS)["at"])
			elif not clearing.has_point(at) and _rng.randf() < 0.45:
				ground.set_cell(at, Source.FLOOR, _pick(SHADE_GRASS)["at"])
			else:
				ground.set_cell(at, Source.FLOOR, _pick(GRASS)["at"])
		start += bend
	return trail


func _paint_decor(decor: TileMapLayer, map: Vector2i, trail: Dictionary[Vector2i, bool]) -> void:
	for y in map.y:
		for x in map.x:
			var at: Vector2i = Vector2i(x, y)
			if trail.has(at) or _rng.randf() >= DECOR_CHANCE:
				continue
			decor.set_cell(at, Source.DETAIL, _pick(DECOR)["at"])


## Scatter trees over every cell outside the field, one row past the map's edge
## so canopies rooted off-map still fill it. Candidates are visited in a seeded
## random order and a tree is kept only where no other trunk is too close.
func _plant_trees(trees: TileMapLayer, map: Vector2i) -> void:
	var clearing: Rect2i = Rect2i(
		Vector2i(BORDER, BORDER), FIELD + Vector2i(0, BOTTOM_SETBACK)
	)
	var candidates: Array[Vector2i] = []
	for y in range(-1, map.y + 1):
		for x in range(-1, map.x + 1):
			var at: Vector2i = Vector2i(x, y)
			if y >= GATE_ROW - 2 and y < BORDER and absi(x - (TRAIL_HEAD + 1)) <= 3:
				continue
			if not clearing.has_point(at):
				candidates.append(at)

	for i in range(candidates.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap

	var planted: Array[Dictionary] = []
	for at: Vector2i in candidates:
		var tree: Dictionary = _pick(TREES)
		var radius: float = tree["radius"]
		var crowded: bool = planted.any(
			func(other: Dictionary) -> bool:
				var gap: float = Vector2(at).distance_to(Vector2(other["at"]))
				return gap < radius + float(other["radius"])
		)
		if crowded:
			continue
		trees.set_cell(at, Source.NATURE, tree["at"])
		planted.append({"at": at, "radius": radius})


## Nestle mossy weathered blue-slate boulders and rocky outcrops along the
## clearing's forest border, keeping the playable kiting field completely open.
func _place_boulders(trees: TileMapLayer, map: Vector2i) -> void:
	var spots: Array[Dictionary] = [
		# Flanking the northern ruined archway along the treeline
		{"at": Vector2i(TRAIL_HEAD - 4, BORDER - 1), "atlas": Vector2i(2, 7)},
		{"at": Vector2i(TRAIL_HEAD + 6, BORDER - 1), "atlas": Vector2i(0, 7)},
		{"at": Vector2i(TRAIL_HEAD - 10, BORDER - 1), "atlas": Vector2i(0, 7)},
		{"at": Vector2i(TRAIL_HEAD + 12, BORDER - 1), "atlas": Vector2i(2, 7)},
		{"at": Vector2i(BORDER + 5, BORDER - 1), "atlas": Vector2i(5, 3)},
		{"at": Vector2i(map.x - BORDER - 6, BORDER - 1), "atlas": Vector2i(5, 3)},
		# Southern and side perimeter outcrops nestled at the tree edge
		{"at": Vector2i(BORDER - 1, BORDER + 5), "atlas": Vector2i(0, 7)},
		{"at": Vector2i(BORDER - 1, BORDER + 16), "atlas": Vector2i(2, 7)},
		{"at": Vector2i(map.x - BORDER, BORDER + 7), "atlas": Vector2i(2, 7)},
		{"at": Vector2i(map.x - BORDER, BORDER + 18), "atlas": Vector2i(0, 7)},
		{"at": Vector2i(BORDER + 8, map.y - BORDER), "atlas": Vector2i(2, 7)},
		{"at": Vector2i(TRAIL_HEAD - 6, map.y - BORDER), "atlas": Vector2i(0, 7)},
		{"at": Vector2i(TRAIL_HEAD + 7, map.y - BORDER), "atlas": Vector2i(2, 7)},
		{"at": Vector2i(map.x - BORDER - 9, map.y - BORDER), "atlas": Vector2i(0, 7)},
	]
	for spot: Dictionary in spots:
		trees.set_cell(spot["at"], Source.NATURE, spot["atlas"])


## One wall per side, filling the tree line from the field's edge to the map's.
func _add_bounds(arena: ArenaMap) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = &"Bounds"
	arena.add_child(body)
	body.owner = arena

	var outer: Rect2 = arena.map_rect
	var inner: Rect2 = arena.playable_rect
	var walls: Dictionary[StringName, Rect2] = {
		&"Top": Rect2(outer.position, Vector2(outer.size.x, inner.position.y - outer.position.y)),
		&"Bottom": Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y),
		&"Left": Rect2(
			outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y
		),
		&"Right": Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y),
	}
	for side: StringName in walls:
		var wall: Rect2 = walls[side]
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = wall.size
		var collider: CollisionShape2D = CollisionShape2D.new()
		collider.name = side
		collider.shape = shape
		collider.position = wall.get_center()
		body.add_child(collider)
		collider.owner = arena


func _pick(options: Array[Dictionary]) -> Dictionary:
	var total: int = 0
	for option: Dictionary in options:
		total += int(option["weight"])
	var roll: int = _rng.randi_range(1, total)
	for option: Dictionary in options:
		roll -= int(option["weight"])
		if roll <= 0:
			return option
	return options.back()


## Save `resource` at `path`, keeping the uid other files refer to it by.
func _save(resource: Resource, path: String) -> bool:
	var uid: int = _existing_uid(path)
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id()

	var folder: String = ProjectSettings.globalize_path(path.get_base_dir())
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("build_arena_map: cannot create %s" % path.get_base_dir())
		return false

	var error: Error = ResourceSaver.save(resource, path)
	if error != OK:
		push_error("build_arena_map: saving %s failed (%d)" % [path, error])
		return false
	error = ResourceSaver.set_uid(path, uid)
	if error != OK:
		push_error("build_arena_map: setting the uid of %s failed (%d)" % [path, error])
		return false
	if path.get_extension() == "tscn" and not _strip_unique_ids(path):
		return false

	print("built %s" % path)
	return true


## The uid in `path`'s header. Read from the file itself, because the engine's
## uid cache only knows files the editor has scanned, and a file this tool made
## headlessly has never been scanned.
func _existing_uid(path: String) -> int:
	if not FileAccess.file_exists(path):
		return ResourceUID.INVALID_ID
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ResourceUID.INVALID_ID
	var found: RegExMatch = RegEx.create_from_string("uid=\"(uid://[^\"]+)\"").search(
		file.get_line()
	)
	file.close()
	return ResourceUID.text_to_id(found.get_string(1)) if found else ResourceUID.INVALID_ID


## Node unique_ids are random on every save, so they would turn each re-run into
## a diff. A scene loads fine without them, and nothing instanced from this one
## overrides its nodes, so they are dropped and the output depends on SEED alone.
func _strip_unique_ids(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("build_arena_map: cannot reopen %s" % path)
		return false
	var text: String = file.get_as_text()
	file.close()

	text = RegEx.create_from_string(" unique_id=\\d+").sub(text, "", true)
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("build_arena_map: cannot rewrite %s" % path)
		return false
	file.store_string(text)
	file.close()
	return true
