class_name RarityData
extends Resource
## One rarity of equipment. Instances live in resources/rarities/, one file per
## rarity, named after its id (DESIGN.md section 5.6).
##
## A higher rarity is strictly better: it scales what the item gives, turns up
## less often, and is marked with a frame and a glow. Every number is a
## placeholder until the gear can be played.

const DIRECTORY: String = "res://resources/rarities"
const FILE_SUFFIX: String = ".tres"
const COMMON: StringName = &"common"
const OUTLINE_SHADER_PATH: String = "res://shaders/item_outline.gdshader"
const HERO_OUTLINE_SHADER_PATH: String = "res://shaders/hero_rarity_outline.gdshader"
## The glow texture's side in pixels, and how many bands it is drawn in. Few
## bands keep it crisp against the pixel art.
const GLOW_SIZE: int = 24
const GLOW_BANDS: int = 4
## Radians a second of a pulsing glow, and how far it dims at the bottom of the
## pulse: 0.3 dips to 70%.
const PULSE_SPEED: float = 3.0
const PULSE_DEPTH: float = 0.3
## Glow strength endpoints used to scale hero silhouette rim intensity, sheen,
## and outer halo across glowing tiers (Uncommon through Legendary).
const RIM_STRENGTH_MIN: float = 0.35
const RIM_STRENGTH_SPAN: float = 0.35
const HALO_STRENGTH_MIN: float = 0.50
const HALO_STRENGTH_SPAN: float = 0.20
## How strongly difficulty favours higher rarities: at full difficulty a rarity's
## weight is multiplied by 1 plus this for each step above Common. A placeholder.
const DIFFICULTY_GAIN: float = 1.5

static var _glow_texture: ImageTexture = null

@export var id: StringName = &""
@export var display_name: String = ""
## Lowest first. Sorts rarities from worst to best.
@export_range(0, 9) var order: int = 0
## The colour of the frame, the glow and the weapon's outline.
@export var color: Color = Color.WHITE

@export_group("Stats")
## What the item's numbers are multiplied by: 1.25 is a quarter more.
@export_range(1.0, 5.0, 0.05) var stat_multiplier: float = 1.0

@export_group("Drops")
## This rarity's share of drops. Only the ratio to the other rarities counts.
@export_range(0.0, 100.0, 0.5) var drop_weight: float = 1.0

@export_group("Selling")
## What fraction of the store's price for the item an inventory sells it for.
## Below 1.0 at every rarity, so selling never beats buying, and higher for a
## higher rarity.
@export_range(0.0, 1.0, 0.05) var sell_fraction: float = 0.25

@export_group("Look")
## Whether menus draw a frame around the item. Off for the plain rarity, so a
## full inventory is not a wall of borders.
@export var framed: bool = true
## How bright the rarity glow (behind icons and on the hero's silhouette rim)
## is; 0 has none.
@export_range(0.0, 1.0, 0.05) var glow_strength: float = 0.0
## Whether the glow slowly pulses and emits rising pixel motes on the hero.
@export var glow_pulse: bool = false

var _material: ShaderMaterial = null


## Every rarity, worst first.
static func all() -> Array[RarityData]:
	var found: Array[RarityData] = []
	# ResourceLoader rather than DirAccess, so the listing still matches the
	# resources after export, where files are remapped.
	for file: String in ResourceLoader.list_directory(DIRECTORY):
		if not file.ends_with(FILE_SUFFIX):
			continue
		var rarity: RarityData = find(StringName(file.trim_suffix(FILE_SUFFIX)))
		if rarity != null:
			found.append(rarity)
	found.sort_custom(RarityData._by_order)
	return found


## The rarity with `rarity_id`, or null with an error if there is none.
static func find(rarity_id: StringName) -> RarityData:
	var path: String = DIRECTORY.path_join("%s%s" % [rarity_id, FILE_SUFFIX])
	if not ResourceLoader.exists(path):
		push_error("RarityData: no rarity '%s' at %s." % [rarity_id, path])
		return null
	var data: RarityData = load(path) as RarityData
	if data == null:
		push_error("RarityData: %s is not a RarityData." % path)
	return data


## The best rarity there is, or null with an error when there are none.
static func highest() -> RarityData:
	var rarities: Array[RarityData] = all()
	if rarities.is_empty():
		push_error("RarityData: there are no rarities.")
		return null
	return rarities[rarities.size() - 1]


## The rarity one step above `rarity_id`, or null when it is already the best
## (or unknown).
static func next_above(rarity_id: StringName) -> RarityData:
	var rarities: Array[RarityData] = all()
	for i: int in rarities.size() - 1:
		if rarities[i].id == rarity_id:
			return rarities[i + 1]
	return null


## Pick a rarity at random, weighted by each one's `drop_weight_at(difficulty)`.
## Null, with an error, when no rarity can drop.
static func roll(rng: RandomNumberGenerator, difficulty: float = 0.0) -> RarityData:
	var rarities: Array[RarityData] = all()
	var total: float = 0.0
	for rarity: RarityData in rarities:
		total += rarity.drop_weight_at(difficulty)
	if total <= 0.0:
		push_error("RarityData: no rarity has a drop weight, so none can drop.")
		return null

	var pick: float = rng.randf() * total
	for rarity: RarityData in rarities:
		var weight: float = rarity.drop_weight_at(difficulty)
		pick -= weight
		if pick < 0.0 and weight > 0.0:
			return rarity
	# Rounding can leave the pick just past the end; the last that can drop wins.
	for i: int in range(rarities.size() - 1, -1, -1):
		if rarities[i].drop_weight_at(difficulty) > 0.0:
			return rarities[i]
	return null


## This rarity's share of drops at `difficulty`, from 0.0 to 1.0 (see
## QuestData.start_difficulty). Each step up in rarity gains DIFFICULTY_GAIN of
## its weight per unit of difficulty, so a harder run shifts drops upwards
## without ever removing the common ones.
func drop_weight_at(difficulty: float) -> float:
	return drop_weight * (1.0 + difficulty * DIFFICULTY_GAIN * order)


## `points` scaled by this rarity, rounded up so that any higher rarity is
## strictly better even for a bonus of one or two points.
func scale_points(points: int) -> int:
	if points <= 0 or is_equal_approx(stat_multiplier, 1.0):
		return points
	# The small subtraction stops 5 x 1.8 = 9.000000000000002 rounding up to 10.
	return ceili(points * stat_multiplier - 0.0001)


## `value` scaled by this rarity.
func scale_value(value: float) -> float:
	return value * stat_multiplier


## The material that outlines an item's art in this rarity's colour, or null
## when this rarity has no glow. Shared by everything of this rarity.
func get_outline_material() -> ShaderMaterial:
	if glow_strength <= 0.0:
		return null
	if _material == null:
		var shader: Shader = load(OUTLINE_SHADER_PATH) as Shader
		if shader == null:
			push_error("RarityData: cannot load %s." % OUTLINE_SHADER_PATH)
			return null
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter(&"outline_color", color)
		_material.set_shader_parameter(&"pulse_depth", PULSE_DEPTH if glow_pulse else 0.0)
		_material.set_shader_parameter(&"pulse_speed", PULSE_SPEED)
	return _material


## A per-doll material that draws a 1-doll-pixel outer silhouette rim on a
## PaperDoll's CanvasGroup in this rarity's colour, or null when this rarity
## has no glow. Returned fresh per caller because `pixel_scale` depends on each
## doll's screen scale (1x in the arena, 2x in menus).
func create_silhouette_material() -> ShaderMaterial:
	if glow_strength <= 0.0:
		return null
	var shader: Shader = load(HERO_OUTLINE_SHADER_PATH) as Shader
	if shader == null:
		push_error("RarityData: cannot load %s." % HERO_OUTLINE_SHADER_PATH)
		return null
	var tier: float = clampf((glow_strength - RIM_STRENGTH_MIN) / RIM_STRENGTH_SPAN, 0.0, 1.0)
	var rim_alpha: float = lerpf(0.68, 1.0, sqrt(tier))
	var shimmer: float = lerpf(0.0, 0.55, tier)
	var halo_alpha: float = 0.0
	if glow_pulse:
		var halo_t: float = clampf(
			(glow_strength - HALO_STRENGTH_MIN) / HALO_STRENGTH_SPAN, 0.0, 1.0
		)
		halo_alpha = lerpf(0.08, 0.28, halo_t)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"outline_color", color)
	material.set_shader_parameter(&"rim_alpha", rim_alpha)
	material.set_shader_parameter(&"pulse_depth", PULSE_DEPTH if glow_pulse else 0.0)
	material.set_shader_parameter(&"pulse_speed", PULSE_SPEED)
	material.set_shader_parameter(&"shimmer_strength", shimmer)
	material.set_shader_parameter(&"halo_alpha", halo_alpha)
	return material


## The glow's brightness `seconds` into a pulse: steady unless this rarity
## pulses.
func glow_at(seconds: float) -> float:
	if not glow_pulse:
		return glow_strength
	return glow_strength * (1.0 - PULSE_DEPTH * (0.5 + 0.5 * sin(seconds * PULSE_SPEED)))


## A white disc fading outwards in a few hard bands, tinted by whoever draws it.
## Shared by every glow.
static func glow_texture() -> Texture2D:
	if _glow_texture != null:
		return _glow_texture
	var image: Image = Image.create_empty(GLOW_SIZE, GLOW_SIZE, false, Image.FORMAT_RGBA8)
	var centre: Vector2 = Vector2.ONE * (GLOW_SIZE - 1) * 0.5
	for y: int in GLOW_SIZE:
		for x: int in GLOW_SIZE:
			var level: float = 1.0 - Vector2(x, y).distance_to(centre) / (GLOW_SIZE * 0.5)
			if level <= 0.0:
				continue
			var band: float = ceilf(level * GLOW_BANDS) / GLOW_BANDS
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, band))
	_glow_texture = ImageTexture.create_from_image(image)
	return _glow_texture


static func _by_order(a: RarityData, b: RarityData) -> bool:
	return a.order < b.order
