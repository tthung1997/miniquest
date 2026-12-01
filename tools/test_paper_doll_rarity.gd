## Run from the repo root:
##   godot_console --headless --path . --script res://tools/test_paper_doll_rarity.gd
extends SceneTree

const DOLL_SCENE: PackedScene = preload("res://scenes/paper_doll.tscn")

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	await _check_scene_structure()
	await _check_non_weapon_rarity_tiers()
	await _check_weapon_independence()
	await _check_pixel_scale_per_doll()
	await _check_die_and_revive_motes()
	quit(0 if _failures == 0 else 1)


func _check_scene_structure() -> void:
	var doll: PaperDoll = DOLL_SCENE.instantiate()
	root.add_child(doll)
	await process_frame

	_expect(doll.get_node_or_null("Aura") == null,
		"Legacy circular Aura node must be removed from PaperDoll.")
	var silhouette: Node = doll.get_node_or_null("Silhouette")
	var motes: Node = doll.get_node_or_null("RarityMotes")
	var weapon: Node = doll.get_node_or_null("Weapon")
	_expect(silhouette is CanvasGroup, "PaperDoll must composite body and gear in a CanvasGroup.")
	_expect(motes is RarityMotes, "PaperDoll must include a RarityMotes child.")
	_expect(weapon is AnimatedSprite2D and weapon.get_parent() == doll,
		"Weapon must sit outside Silhouette so its rarity outline stays independent.")
	_expect(motes.get_index() < silhouette.get_index()
		and silhouette.get_index() < weapon.get_index(),
		"Draw order must be RarityMotes -> Silhouette -> Weapon.")

	doll.free()


func _check_non_weapon_rarity_tiers() -> void:
	var doll: PaperDoll = DOLL_SCENE.instantiate()
	root.add_child(doll)
	await process_frame

	var silhouette: CanvasGroup = doll.get_node("Silhouette")
	var motes: RarityMotes = doll.get_node("RarityMotes")

	# Common: no silhouette material, no motes.
	doll.wear_armour(_make_armour(&"common"))
	_expect(silhouette.material == null, "Common armour must not attach a silhouette shader.")
	_expect(not motes.visible and not motes.is_processing(),
		"Common armour must keep RarityMotes hidden and idle.")

	# Uncommon vs Rare: steady rim, stronger on Rare, no pulse/halo/motes.
	doll.wear_armour(_make_armour(&"uncommon"))
	var uncommon_mat: ShaderMaterial = silhouette.material as ShaderMaterial
	_expect(uncommon_mat != null, "Uncommon armour must attach a silhouette ShaderMaterial.")
	_expect(uncommon_mat.get_shader_parameter(&"outline_color") == RarityData.find(&"uncommon").color,
		"Uncommon silhouette colour must match RarityData.")
	_expect(is_zero_approx(float(uncommon_mat.get_shader_parameter(&"pulse_depth"))),
		"Uncommon silhouette rim must not pulse.")
	_expect(is_zero_approx(float(uncommon_mat.get_shader_parameter(&"halo_alpha"))),
		"Uncommon silhouette rim must not add an outer halo.")
	_expect(not motes.visible and not motes.is_processing(),
		"Uncommon armour must not emit motes.")

	doll.wear_armour(_make_armour(&"rare"))
	var rare_mat: ShaderMaterial = silhouette.material as ShaderMaterial
	_expect(rare_mat != null, "Rare armour must attach a silhouette ShaderMaterial.")
	_expect(float(rare_mat.get_shader_parameter(&"rim_alpha"))
		> float(uncommon_mat.get_shader_parameter(&"rim_alpha")),
		"Rare rim alpha must read stronger than Uncommon.")
	_expect(not motes.visible and not motes.is_processing(),
		"Rare armour must not emit motes.")

	# Epic boots beat Common armour -> pulses and shows motes.
	doll.wear_armour(_make_armour(&"common"))
	var epic_boots: BootsItem = BootsItem.create(&"wind_walkers")
	epic_boots.rarity = &"epic"
	doll.wear_boots(epic_boots)
	var epic_mat: ShaderMaterial = silhouette.material as ShaderMaterial
	_expect(epic_mat != null
		and epic_mat.get_shader_parameter(&"outline_color") == RarityData.find(&"epic").color,
		"Highest non-weapon rarity (Epic boots over Common armour) must drive the silhouette.")
	_expect(float(epic_mat.get_shader_parameter(&"pulse_depth")) > 0.0,
		"Epic silhouette rim must pulse.")
	_expect(motes.visible and motes.is_processing(),
		"Epic non-weapon gear must activate RarityMotes.")

	# Legendary armour beats Epic boots -> stronger halo and shimmer.
	doll.wear_armour(_make_armour(&"legendary"))
	var leg_mat: ShaderMaterial = silhouette.material as ShaderMaterial
	_expect(leg_mat != null
		and leg_mat.get_shader_parameter(&"outline_color") == RarityData.find(&"legendary").color,
		"Legendary armour must override Epic boots on the silhouette.")
	_expect(float(leg_mat.get_shader_parameter(&"halo_alpha"))
		> float(epic_mat.get_shader_parameter(&"halo_alpha")),
		"Legendary silhouette must have a stronger outer halo than Epic.")
	_expect(motes.visible and motes.is_processing(),
		"Legendary non-weapon gear must keep RarityMotes active.")

	# Unequipping glowing non-weapon gear clears both silhouette material and motes.
	doll.wear_armour(null)
	doll.wear_boots(null)
	_expect(silhouette.material == null,
		"Clearing armour and boots must remove the silhouette shader.")
	_expect(not motes.visible and not motes.is_processing(),
		"Clearing armour and boots must hide and stop RarityMotes.")

	doll.free()


func _check_weapon_independence() -> void:
	var doll: PaperDoll = DOLL_SCENE.instantiate()
	root.add_child(doll)
	await process_frame

	var silhouette: CanvasGroup = doll.get_node("Silhouette")
	var motes: RarityMotes = doll.get_node("RarityMotes")
	var weapon_layer: AnimatedSprite2D = doll.get_node("Weapon")

	var sword: WeaponItem = WeaponItem.create(&"sword")
	sword.rarity = &"legendary"
	doll.wear_armour(_make_armour(&"common"))
	doll.wield(sword)

	_expect(weapon_layer.material is ShaderMaterial,
		"Held Legendary weapon must keep its own outline ShaderMaterial.")
	_expect(silhouette.material == null,
		"A Legendary weapon alone must not add a hero silhouette rim when armour/boots are Common.")
	_expect(not motes.visible and not motes.is_processing(),
		"A Legendary weapon alone must not activate hero RarityMotes.")

	doll.free()


func _check_pixel_scale_per_doll() -> void:
	var anchor_1x: Node2D = Node2D.new()
	var anchor_2x: Node2D = Node2D.new()
	root.add_child(anchor_1x)
	root.add_child(anchor_2x)

	var doll_1x: PaperDoll = DOLL_SCENE.instantiate()
	var doll_2x: PaperDoll = DOLL_SCENE.instantiate()
	doll_1x.wear_armour(_make_armour(&"legendary"))
	doll_2x.wear_armour(_make_armour(&"legendary"))
	anchor_1x.add_child(doll_1x)
	anchor_2x.add_child(doll_2x)
	# Mirror Hub/HeroSlotCard setting parent scale after children are ready.
	anchor_2x.scale = Vector2(2.0, 2.0)
	await process_frame

	var mat_1x: ShaderMaterial = doll_1x.get_node("Silhouette").material as ShaderMaterial
	var mat_2x: ShaderMaterial = doll_2x.get_node("Silhouette").material as ShaderMaterial
	_expect(mat_1x != null and mat_2x != null and mat_1x != mat_2x,
		"Dolls of the same rarity must hold independent silhouette materials for per-doll pixel_scale.")
	if mat_1x != null and mat_2x != null:
		var scale_1x: Vector2 = mat_1x.get_shader_parameter(&"pixel_scale")
		var scale_2x: Vector2 = mat_2x.get_shader_parameter(&"pixel_scale")
		_expect(scale_1x.x > 0.0 and is_equal_approx(scale_2x.x, scale_1x.x * 2.0),
			"A 2x doll must double its silhouette pixel_scale without affecting a 1x doll.")

	anchor_1x.free()
	anchor_2x.free()


func _check_die_and_revive_motes() -> void:
	var doll: PaperDoll = DOLL_SCENE.instantiate()
	doll.wear_armour(_make_armour(&"epic"))
	root.add_child(doll)
	await process_frame

	var motes: RarityMotes = doll.get_node("RarityMotes")
	_expect(motes.visible and motes.is_processing(),
		"Epic armour must enable RarityMotes before death.")
	doll.die()
	_expect(not motes.visible and not motes.is_processing(),
		"PaperDoll.die() must hide and stop RarityMotes.")
	doll.revive()
	_expect(motes.visible and motes.is_processing(),
		"PaperDoll.revive() must restore RarityMotes for glowing non-weapon gear.")

	doll.free()


func _make_armour(rarity_id: StringName) -> ArmourItem:
	var armour: ArmourItem = ArmourItem.new()
	armour.pool = &"mage"
	armour.hat_id = 1
	armour.shirt_id = 1
	armour.pants_id = 1
	armour.rarity = rarity_id
	return armour


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
