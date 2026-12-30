extends SceneTree

const _SHOES: RecipeData = preload("res://resources/recipes/leather_shoes.tres")
const _SWORD: RecipeData = preload("res://resources/recipes/sword.tres")
const _MAGE_ARMOUR: RecipeData = preload("res://resources/recipes/mage_armour.tres")
const _CHIP: MaterialData = preload("res://resources/materials/briar_amber_chip.tres")
const _SHARD: MaterialData = preload("res://resources/materials/briar_amber_shard.tres")
const _HEART: MaterialData = preload("res://resources/materials/briar_amber_heart.tres")
const _LINEN: MaterialData = preload("res://resources/materials/linen.tres")
const _LEATHER: StringName = &"leather_strip"

var _failures: int = 0


func _initialize() -> void:
	_test_unlocks_and_shoes()
	_test_rejected_crafts()
	_test_armour_choices()
	_test_catalyst_odds()
	_test_save_round_trip()
	quit(1 if _failures > 0 else 0)


func _test_unlocks_and_shoes() -> void:
	var catalog: Array[RecipeData] = RecipeData.all()
	_expect(catalog.has(_SHOES) and catalog.has(_SWORD) and catalog.has(_MAGE_ARMOUR),
		"Discover all starter recipes without a hardcoded catalog.")
	var hero := HeroData.new()
	var other := HeroData.new()
	hero.gold = 50
	_expect(hero.learn_recipe(_SHOES.id), "Learn a recipe once.")
	_expect(not hero.learn_recipe(_SHOES.id) and hero.known_recipe_ids() == [_SHOES.id],
		"A repeat grant does not duplicate the unlock.")
	_expect(not other.knows_recipe(_SHOES.id), "Unlocks are per hero.")
	hero.grant_material(_LEATHER, 4)
	hero.grant_material(_LINEN.id, 2)
	var snapshots: Array[Vector3i] = []
	var observe: Callable = func() -> void:
		snapshots.append(Vector3i(
			hero.material_count(_LEATHER), hero.material_count(_LINEN.id), hero.inventory.size()
		))
	hero.changed.connect(observe)
	for _i: int in 2:
		_expect(CraftingService.refusal(hero, _SHOES).is_empty(), "An affordable craft is ready.")
		var item: EquipmentItem = CraftingService.craft(hero, _SHOES)
		_expect(item is BootsItem and item.boots_id == &"leather_shoes",
			"The reusable recipe crafts the selected template without a catalyst.")
		if item is BootsItem:
			_expect(item.get_stat_bonuses() == {
				&"vitality": item.get_rarity().scale_points(_SHOES.boots.stat_bonuses[&"vitality"])
			}, "Boots keep their template bonuses with existing rarity scaling.")
	hero.changed.disconnect(observe)
	_expect(snapshots == [Vector3i(2, 1, 1), Vector3i(0, 0, 2)] and hero.gold == 50,
		"Each craft publishes one complete exchange without charging gold.")
	var sword: EquipmentItem = CraftingService.craft(_ready_hero(_SWORD), _SWORD)
	_expect(sword is WeaponItem and sword.weapon_id == &"sword",
		"The weapon recipe uses its existing template.")


func _test_rejected_crafts() -> void:
	var hero := HeroData.new()
	hero.grant_material(_LEATHER, 2)
	hero.grant_material(_CHIP.id, 1)
	_expect(CraftingService.craft(hero, _SHOES, Vector3i.ZERO, _CHIP) == null,
		"Reject an unlearned recipe.")
	hero.learn_recipe(_SHOES.id)
	_expect(CraftingService.craft(hero, _SHOES, Vector3i.ZERO, _CHIP) == null,
		"Reject a craft missing its second ingredient.")
	_expect(hero.material_count(_LEATHER) == 2 and hero.material_count(_CHIP.id) == 1
		and hero.inventory.is_empty(), "Missing inputs consume nothing.")
	hero.grant_material(_LINEN.id, 1)
	_expect(CraftingService.craft(hero, _SHOES, Vector3i.ONE, _CHIP) == null,
		"Reject cosmetic choices for fixed-template gear.")
	_expect(CraftingService.craft(hero, _SHOES, Vector3i.ZERO, _LINEN) == null,
		"An ordinary material cannot serve as a catalyst.")
	_expect(CraftingService.craft(hero, _SHOES, Vector3i.ZERO, _HEART) == null,
		"Reject an eligible but unowned catalyst.")

	var consumes_chip: RecipeData = _SHOES.duplicate()
	var extra := RecipeIngredient.new()
	extra.material = _CHIP
	consumes_chip.ingredients = [_SHOES.ingredients[0], _SHOES.ingredients[1], extra]
	_expect(CraftingService.craft(hero, consumes_chip, Vector3i.ZERO, _CHIP) == null,
		"A catalyst that is also an ingredient must be covered twice.")
	var invalid_odds: RecipeData = _SHOES.duplicate()
	invalid_odds.rarity_weights = {&"common": 1.0}
	_expect(CraftingService.craft(hero, invalid_odds, Vector3i.ZERO, _CHIP) == null,
		"A recipe cannot guarantee a rarity.")
	var missing_template: RecipeData = _SHOES.duplicate()
	missing_template.boots = BootsData.new()
	missing_template.boots.id = &"missing_crafting_template"
	_expect(CraftingService.craft(hero, missing_template, Vector3i.ZERO, _CHIP) == null,
		"A failed equipment factory does not commit the craft.")
	_expect(hero.inventory.is_empty(), "Rejected crafts grant no items.")
	hero.inventory.resize(hero.inventory_capacity())
	_expect(CraftingService.craft(hero, _SHOES, Vector3i.ZERO, _CHIP) == null,
		"Reject a craft when the gear bag is full.")
	_expect(hero.material_count(_LEATHER) == 2 and hero.material_count(_LINEN.id) == 1
		and hero.material_count(_CHIP.id) == 1 and hero.is_inventory_full(),
		"Rejected crafts leave ingredient and catalyst balances untouched.")


func _test_armour_choices() -> void:
	var hero: HeroData = _ready_hero(_MAGE_ARMOUR)
	var first_look := Vector3i(1, 2, 3)
	var second_look := Vector3i(4, 5, 6)
	var preview: EquipmentItem = CraftingService.preview_item(_MAGE_ARMOUR, first_look)
	_expect(preview is ArmourItem and preview.hat_id == 1 and preview.stat_points.is_empty(),
		"The appearance preview does not roll stats.")
	_expect(CraftingService.craft(hero, _MAGE_ARMOUR, Vector3i(99, 2, 3)) == null,
		"Reject a piece outside the selected pool.")
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var first: EquipmentItem = CraftingService.craft(hero, _MAGE_ARMOUR, first_look, null, rng)
	rng.seed = 123
	var second: EquipmentItem = CraftingService.craft(
		_ready_hero(_MAGE_ARMOUR), _MAGE_ARMOUR, second_look, null, rng
	)
	if first is ArmourItem and second is ArmourItem:
		_expect(first.pool == &"mage" and first.hat_id == 1 and first.shirt_id == 2
			and first.pants_id == 3 and second.hat_id == 4 and second.shirt_id == 5
			and second.pants_id == 6, "Keep the exact chosen pieces.")
		_expect(first.stat_points.has(&"intelligence") and first.stat_points.has(&"vitality")
			and first.stat_points == second.stat_points and first.rarity == second.rarity,
			"Cosmetics do not affect the existing class stat roll or rarity.")
		_expect(hero.inventory.size() == 1 and hero.equip(first) and hero.armour == first,
			"Three pieces craft and equip as one armour item.")
	else:
		_expect(false, "Both valid sets of choices craft armour.")

	var hatless: RecipeData = _MAGE_ARMOUR.duplicate()
	hatless.armour_class = preload("res://resources/classes/novice.tres")
	var novice: HeroData = _ready_hero(hatless)
	_expect(CraftingService.craft(novice, hatless, Vector3i.ONE) == null,
		"A hatless pool rejects a hat selection.")
	var item: EquipmentItem = CraftingService.craft(novice, hatless, Vector3i(0, 1, 1))
	_expect(item is ArmourItem and item.hat_id == 0 and item.stat_points == {&"vitality": 1},
		"Hatless armour accepts no hat and preserves the fixed Novice stats.")


func _test_catalyst_odds() -> void:
	var catalysts: Array[MaterialData] = [null, _CHIP, _SHARD, _HEART]
	var previous: float = 0.0
	for catalyst: MaterialData in catalysts:
		var odds: Dictionary[StringName, float] = CraftingService.rarity_odds(_SHOES, catalyst)
		var total: float = 0.0
		for probability: float in odds.values():
			total += probability
			_expect(probability > 0.0 and probability < 1.0,
				"Starter rarities remain possible and never guaranteed.")
		var legendary: float = odds.get(&"legendary", 0.0)
		_expect(is_equal_approx(total, 1.0) and legendary > previous,
			"Normalized odds and increasingly strong catalyst tiers.")
		previous = legendary

	const SAMPLES: int = 500
	var hero: HeroData = _ready_hero(_SHOES, _HEART, SAMPLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 80
	var common: int = 0
	for _i: int in SAMPLES:
		var item: EquipmentItem = CraftingService.craft(hero, _SHOES, Vector3i.ZERO, _HEART, rng)
		if item is not BootsItem or item.boots_id != &"leather_shoes":
			_expect(false, "A catalyst changes rarity, not the output template.")
			break
		if item.rarity == RarityData.COMMON:
			common += 1
		hero.remove_from_inventory(item)
	var forecast: Dictionary[StringName, float] = CraftingService.rarity_odds(_SHOES, _HEART)
	_expect(absf(float(common) / SAMPLES - forecast.get(&"common", 0.0)) < 0.08,
		"Actual rolls follow the preview rather than unmodified odds.")
	_expect(hero.material_count(_HEART.id) == 0, "A successful craft consumes one catalyst.")


func _test_save_round_trip() -> void:
	var path: String = "user://test_crafting_%d.tres" % OS.get_process_id()
	var old := HeroData.new()
	old.format_version = 6
	old.grant_material(_LINEN.id, 4)
	var hero: HeroData = _save_and_load(old, path)
	if hero != null:
		_expect(hero.upgrade() and hero.known_recipe_ids().is_empty()
			and hero.material_count(_LINEN.id) == 4, "Old saves keep materials but know no recipes.")
		hero.learn_recipe(_MAGE_ARMOUR.id)
		hero.grant_material(_LINEN.id, 4)
		hero.grant_material(_LEATHER, 2)
		hero.grant_material(_SHARD.id, 2)
		var pieces := Vector3i(1, 2, 3)
		var crafted: EquipmentItem = CraftingService.craft(hero, _MAGE_ARMOUR, pieces, _SHARD)
		_expect(crafted is ArmourItem, "Craft armour before saving it.")
		var loaded: HeroData = _save_and_load(hero, path)
		if loaded != null:
			_expect(loaded.format_version == HeroData.FORMAT_VERSION
				and loaded.known_recipe_ids() == [_MAGE_ARMOUR.id]
				and loaded.material_count(_SHARD.id) == 1 and loaded.material_count(_LINEN.id) == 4,
				"Reload the recipe IDs and remaining quantities.")
			var item: EquipmentItem = loaded.inventory[0] if loaded.inventory.size() == 1 else null
			_expect(item is ArmourItem and crafted is ArmourItem and item.hat_id == pieces.x
				and item.shirt_id == pieces.y and item.pants_id == pieces.z
				and item.rarity == crafted.rarity and item.stat_points == crafted.stat_points,
				"Reload the crafted armour exactly.")
	if FileAccess.file_exists(path):
		_expect(DirAccess.remove_absolute(path) == OK, "Remove the temporary hero save.")


func _save_and_load(hero: HeroData, path: String) -> HeroData:
	if ResourceSaver.save(hero, path) != OK:
		_expect(false, "Save the hero resource.")
		return null
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	if loaded is HeroData:
		return loaded
	_expect(false, "Reload the hero from disk.")
	return null


func _ready_hero(recipe: RecipeData, catalyst: MaterialData = null, count: int = 1) -> HeroData:
	var hero := HeroData.new()
	hero.learn_recipe(recipe.id)
	var costs: Dictionary[StringName, int] = CraftingService.material_costs(recipe, catalyst)
	for id: StringName in costs:
		hero.grant_material(id, costs[id] * count)
	return hero


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
