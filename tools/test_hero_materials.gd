extends SceneTree

const _STARTER_MATERIALS: Array[MaterialData] = [
	preload("res://resources/materials/iron_ingot.tres"),
	preload("res://resources/materials/leather_strip.tres"),
	preload("res://resources/materials/linen.tres"),
]
const _EXTRA_ID: StringName = &"test_silk"

var _failures: int = 0


func _initialize() -> void:
	_test_starter_materials()
	_test_stash()
	_test_save_round_trip()
	quit(1 if _failures > 0 else 0)


func _test_starter_materials() -> void:
	var ids: Array[StringName] = []
	for material: MaterialData in _STARTER_MATERIALS:
		_expect(not material.id.is_empty() and not ids.has(material.id), "Unique material ID.")
		ids.append(material.id)
		_expect(not material.display_name.is_empty(), "Material has a display name.")
		_expect(material.icon != null and material.icon.get_size() == Vector2(16, 16),
			"Material has a 16x16 icon: %s." % material.id)


func _test_stash() -> void:
	var hero := HeroData.new()
	var other := HeroData.new()
	var extra := MaterialData.new()
	extra.id = _EXTRA_ID
	var gear_slots: int = hero.inventory_capacity()
	hero.inventory.resize(gear_slots)
	_expect(hero.grant_material(extra.id, 4), "Grant a new material with a full gear bag.")
	_expect(hero.grant_material(extra.id, 2), "Grant a second stack of the same material.")
	_expect(hero.spend_material(extra.id, 1), "Spend part of a stack.")
	_expect(not hero.spend_material(extra.id, 6), "Reject spending more than is owned.")
	_expect(not hero.grant_material(extra.id, -1), "Reject a negative grant.")
	_expect(not hero.spend_material(extra.id, 0), "Reject zero spend.")
	_expect(not hero.grant_material(&"", 1), "Reject an empty ID.")
	_expect(hero.material_count(extra.id) == 5, "Rejected operations leave the count intact.")
	_expect(other.material_count(extra.id) == 0, "Materials are not shared across heroes.")
	_expect(hero.inventory.size() == gear_slots and hero.is_inventory_full(),
		"Material operations leave the gear bag unchanged.")
	_expect(hero.spend_material(extra.id, 5) and hero.material_count(extra.id) == 0,
		"Spending the entire stack leaves no materials.")


func _test_save_round_trip() -> void:
	var hero := HeroData.new()
	hero.format_version = 5
	hero.gold = 30
	var path: String = "user://test_hero_materials_%d.tres" % OS.get_process_id()
	var loaded: HeroData = _save_and_load(hero, path)
	if loaded != null:
		_expect(loaded.upgrade(), "Upgrade a version 5 hero.")
		_expect(loaded.material_count(_EXTRA_ID) == 0 and loaded.gold == 30,
			"Old saves start with no materials and preserve existing fields.")
		_expect(loaded.grant_material(_EXTRA_ID, 3), "Grant a material to the upgraded hero.")
		var reloaded: HeroData = _save_and_load(loaded, path)
		if reloaded != null:
			_expect(reloaded.format_version == HeroData.FORMAT_VERSION,
				"The upgraded version survives saving.")
			_expect(reloaded.material_count(_EXTRA_ID) == 3,
				"A material outside the starter set survives saving by ID.")
	if FileAccess.file_exists(path):
		_expect(DirAccess.remove_absolute(path) == OK, "Remove the temporary hero save.")


func _save_and_load(hero: HeroData, path: String) -> HeroData:
	if ResourceSaver.save(hero, path) != OK:
		_expect(false, "Write a temporary hero save.")
		return null
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	if loaded is HeroData:
		return loaded
	_expect(false, "Reload the hero from disk.")
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
