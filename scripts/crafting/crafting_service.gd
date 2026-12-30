class_name CraftingService
extends RefCounted
## Chooses the gear before committing, then rolls rarity and grants one item.
## Armour selections use (hat, shirt, pants), with zero for a missing piece.

const _MAX_COST: int = 9223372036854775807


static func can_use_catalyst(recipe: RecipeData, catalyst: MaterialData) -> bool:
	return (
		recipe != null and recipe.accepts_catalyst and catalyst != null and catalyst.is_catalyst()
	)


## Total material quantities by ID, including one selected catalyst. Empty on error.
static func material_costs(
	recipe: RecipeData, catalyst: MaterialData = null
) -> Dictionary[StringName, int]:
	if recipe == null or recipe.ingredients.is_empty():
		push_error("CraftingService: a recipe needs ingredients.")
		return {}
	if catalyst != null and not can_use_catalyst(recipe, catalyst):
		push_error("CraftingService: this recipe cannot use the selected catalyst.")
		return {}
	var costs: Dictionary[StringName, int] = {}
	if catalyst != null:
		costs[catalyst.id] = 1
	for ingredient: RecipeIngredient in recipe.ingredients:
		if ingredient == null or ingredient.material == null or ingredient.quantity <= 0:
			push_error("CraftingService: invalid ingredient in recipe '%s'." % recipe.id)
			return {}
		var material_id: StringName = ingredient.material.id
		var prior: int = costs.get(material_id, 0)
		if material_id.is_empty() or ingredient.quantity > _MAX_COST - prior:
			push_error("CraftingService: invalid material cost in recipe '%s'." % recipe.id)
			return {}
		costs[material_id] = prior + ingredient.quantity
	return costs


## Probabilities from 0 to 1, keyed by rarity ID in rarity order. The actual
## roll samples this same distribution. Empty on error.
static func rarity_odds(
	recipe: RecipeData, catalyst: MaterialData = null
) -> Dictionary[StringName, float]:
	if recipe == null or (catalyst != null and not can_use_catalyst(recipe, catalyst)):
		push_error("CraftingService: cannot preview odds for this recipe and catalyst.")
		return {}
	var strength: float = catalyst.catalyst_strength if catalyst != null else 0.0
	var odds: Dictionary[StringName, float] = {}
	var total: float = 0.0
	for rarity: RarityData in RarityData.all():
		if not recipe.rarity_weights.has(rarity.id):
			continue
		var weight: float = recipe.rarity_weights[rarity.id] * (1.0 + strength * rarity.order)
		if not is_finite(weight) or weight < 0.0:
			push_error("CraftingService: invalid rarity weight in recipe '%s'." % recipe.id)
			return {}
		odds[rarity.id] = weight
		total += weight
	if odds.size() != recipe.rarity_weights.size() or total <= 0.0 or not is_finite(total):
		push_error("CraftingService: invalid rarity table in recipe '%s'." % recipe.id)
		return {}
	for rarity_id: StringName in odds:
		odds[rarity_id] /= total
		if odds[rarity_id] >= 1.0:
			push_error("CraftingService: recipe '%s' guarantees a rarity." % recipe.id)
			return {}
	return odds


## An unrolled item for visual previews only, or null with an error.
static func preview_item(recipe: RecipeData, pieces: Vector3i = Vector3i.ZERO) -> EquipmentItem:
	var reason: String = _output_refusal(recipe, pieces)
	if not reason.is_empty():
		push_error("CraftingService: cannot preview item: %s." % reason)
		return null
	return _make_item(recipe, pieces)


## Why the selection cannot be crafted, or an empty string when it can.
static func refusal(
	hero: HeroData, recipe: RecipeData, pieces: Vector3i = Vector3i.ZERO,
	catalyst: MaterialData = null
) -> String:
	return _prepare(hero, recipe, pieces, catalyst).reason


## Returns the item now carried by the hero, or null without changing any
## balances. The owner of the hero slot saves it via the usual HeroSaves flow.
static func craft(
	hero: HeroData, recipe: RecipeData, pieces: Vector3i = Vector3i.ZERO,
	catalyst: MaterialData = null, rng: RandomNumberGenerator = null
) -> EquipmentItem:
	var attempt: CraftAttempt = _prepare(hero, recipe, pieces, catalyst)
	if not attempt.reason.is_empty():
		push_warning("CraftingService: cannot craft: %s." % attempt.reason)
		return null
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var item: EquipmentItem = attempt.item
	item.rarity = _roll_rarity(attempt.odds, rng)
	if item is ArmourItem:
		item.roll_stats(rng)
	if not hero.exchange_materials_for_item(item, attempt.costs):
		return null
	return item


static func _prepare(
	hero: HeroData, recipe: RecipeData, pieces: Vector3i, catalyst: MaterialData
) -> CraftAttempt:
	var attempt := CraftAttempt.new()
	if hero == null or recipe == null or not hero.knows_recipe(recipe.id):
		attempt.reason = "Recipe not learned"
	elif hero.is_inventory_full():
		attempt.reason = "Needs a free gear slot"
	elif catalyst != null and not can_use_catalyst(recipe, catalyst):
		attempt.reason = "Catalyst not allowed"
	else:
		attempt.reason = _output_refusal(recipe, pieces)
	if not attempt.reason.is_empty():
		return attempt

	attempt.costs = material_costs(recipe, catalyst)
	if attempt.costs.is_empty():
		attempt.reason = "Invalid ingredient list"
		return attempt
	for id: StringName in attempt.costs:
		var owned: int = hero.material_count(id)
		if owned < attempt.costs[id]:
			attempt.reason = "%s: need %d, have %d" % [
				_material_name(recipe, catalyst, id), attempt.costs[id], owned,
			]
			return attempt
	attempt.odds = rarity_odds(recipe, catalyst)
	if attempt.odds.is_empty():
		attempt.reason = "Invalid rarity odds"
		return attempt
	attempt.item = _make_item(recipe, pieces)
	if attempt.item == null:
		attempt.reason = "Output unavailable"
	return attempt


static func _material_name(recipe: RecipeData, catalyst: MaterialData, id: StringName) -> String:
	var label: String = catalyst.display_name if catalyst != null and catalyst.id == id else ""
	for ingredient: RecipeIngredient in recipe.ingredients:
		if ingredient.material.id == id:
			label = ingredient.material.display_name
			break
	return label if not label.is_empty() else String(id).capitalize()


static func _output_refusal(recipe: RecipeData, pieces: Vector3i) -> String:
	if recipe == null:
		return "No recipe selected"
	var outputs: int = int(recipe.weapon != null) + int(recipe.boots != null)
	outputs += int(recipe.armour_class != null)
	if outputs != 1:
		return "Recipe must have one output"
	if recipe.armour_class == null:
		return "" if pieces == Vector3i.ZERO else "Only armour accepts piece choices"
	var pool: StringName = recipe.armour_class.armour_pool
	if pool.is_empty() or pool != recipe.armour_class.id:
		return "Recipe needs a base-class armour pool"
	for piece: ArmourItem.Piece in ArmourItem.Piece.values():
		var ids: PackedInt32Array = ArmourItem.available_ids(pool, piece)
		if ids.is_empty():
			if pieces[piece] != ArmourItem.NO_PIECE:
				return "This pool has no %s" % ArmourItem.PIECE_FOLDERS[piece]
		elif not ids.has(pieces[piece]):
			return "Select a valid %s" % ArmourItem.PIECE_FOLDERS[piece]
	return "Pool has no armour pieces" if pieces == Vector3i.ZERO else ""


static func _make_item(recipe: RecipeData, pieces: Vector3i) -> EquipmentItem:
	if recipe.weapon != null:
		return WeaponItem.create(recipe.weapon.id)
	if recipe.boots != null:
		return BootsItem.create(recipe.boots.id)
	var armour := ArmourItem.new()
	armour.pool = recipe.armour_class.armour_pool
	armour.hat_id = pieces.x
	armour.shirt_id = pieces.y
	armour.pants_id = pieces.z
	return armour


static func _roll_rarity(
	odds: Dictionary[StringName, float], rng: RandomNumberGenerator
) -> StringName:
	var pick: float = rng.randf()
	var last: StringName = &""
	for id: StringName in odds:
		if odds[id] <= 0.0:
			continue
		last = id
		pick -= odds[id]
		if pick < 0.0:
			return id
	return last


class CraftAttempt:
	var reason: String = ""
	var item: EquipmentItem
	var costs: Dictionary[StringName, int] = {}
	var odds: Dictionary[StringName, float] = {}
