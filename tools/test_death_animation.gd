## Run from the repo root:
##   godot_console --headless --path . --script res://tools/test_death_animation.gd
extends SceneTree

const DOLL_SCENE: PackedScene = preload("res://scenes/paper_doll.tscn")
const HERO_SCENE: PackedScene = preload("res://scenes/hero.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")
const BAMBOO_DATA: EnemyData = preload("res://resources/enemies/bamboo.tres")
const BEAR_DATA: EnemyData = preload("res://resources/enemies/bear.tres")

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	await _check_death_clips_on_layers()
	await _check_paper_doll_die_and_revive()
	await _check_hero_death_lifecycle()
	await _check_enemy_death_dissolve_and_puff()
	quit(0 if _failures == 0 else 1)


func _check_death_clips_on_layers() -> void:
	var doll: PaperDoll = DOLL_SCENE.instantiate()
	doll.wear_armour(_make_armour(&"warrior", &"legendary"))
	doll.wear_boots(BootsItem.create(&"iron_greaves"))
	doll.wield(WeaponItem.create(&"sword"))
	root.add_child(doll)
	await process_frame

	var body: AnimatedSprite2D = doll.get_node("Silhouette/Body")
	var expected: int = body.sprite_frames.get_frame_count(PaperDoll.DEATH_CLIP)
	_expect(body.sprite_frames.has_animation(PaperDoll.DEATH_CLIP),
		"Body SpriteFrames must define a 'death' clip.")
	_expect(expected == 4, "Body 'death' clip must have 4 frames, got %d." % expected)
	_expect(not body.sprite_frames.get_animation_loop(PaperDoll.DEATH_CLIP),
		"Body 'death' clip must not loop.")

	for node_path: String in [
		"Silhouette/Equipment/Hat",
		"Silhouette/Equipment/Shirt",
		"Silhouette/Equipment/Pants",
		"Silhouette/Equipment/Boots",
		"Weapon",
	]:
		var layer: AnimatedSprite2D = doll.get_node(node_path)
		_expect(layer.sprite_frames != null
			and layer.sprite_frames.has_animation(PaperDoll.DEATH_CLIP),
			"Layer %s must carry a 'death' clip." % node_path)
		if layer.sprite_frames != null and layer.sprite_frames.has_animation(PaperDoll.DEATH_CLIP):
			_expect(layer.sprite_frames.get_frame_count(PaperDoll.DEATH_CLIP) == expected,
				"Layer %s 'death' frame count must match body (%d)." % [node_path, expected])

	# Verify crossbow and wand families also carry matching 4-frame death clips.
	for weapon_id: StringName in [&"crossbow", &"wand"]:
		var w_item: WeaponItem = WeaponItem.create(weapon_id)
		var w_frames: SpriteFrames = w_item.frames()
		_expect(w_frames != null and w_frames.has_animation(PaperDoll.DEATH_CLIP)
			and w_frames.get_frame_count(PaperDoll.DEATH_CLIP) == expected,
			"Weapon '%s' must carry a %d-frame 'death' clip." % [weapon_id, expected])

	doll.free()


func _check_paper_doll_die_and_revive() -> void:
	var doll: PaperDoll = DOLL_SCENE.instantiate()
	doll.wear_armour(_make_armour(&"mage", &"legendary"))
	doll.wear_boots(BootsItem.create(&"mystic_boots"))
	doll.wield(WeaponItem.create(&"wand"))
	root.add_child(doll)
	await process_frame

	var body: AnimatedSprite2D = doll.get_node("Silhouette/Body")
	var hat: AnimatedSprite2D = doll.get_node("Silhouette/Equipment/Hat")
	var weapon: AnimatedSprite2D = doll.get_node("Weapon")
	var silhouette: CanvasGroup = doll.get_node("Silhouette")
	var motes: RarityMotes = doll.get_node("RarityMotes")
	var base_rim: float = float(
		(silhouette.material as ShaderMaterial).get_shader_parameter(&"rim_alpha")
	)
	_expect(base_rim > 0.0, "Legendary armour must start with positive rim_alpha.")

	var state: Dictionary = {"finished": 0}
	doll.death_finished.connect(func() -> void: state["finished"] = int(state["finished"]) + 1)
	doll.set_facing_right(false)
	doll.die()

	_expect(doll.is_dying(), "PaperDoll.die() must enter dying state.")
	_expect(is_zero_approx(doll.rotation),
		"Reworked PaperDoll.die() must keep pixel art unrotated (rotation == 0).")
	_expect(body.animation == PaperDoll.DEATH_CLIP,
		"PaperDoll.die() must play the rig 'death' clip.")
	_expect(hat.animation == PaperDoll.DEATH_CLIP and weapon.animation == PaperDoll.DEATH_CLIP,
		"Equipment and weapon layers must sync to the 'death' clip.")
	_expect(not motes.visible and not motes.is_processing(),
		"PaperDoll.die() must hide and stop RarityMotes.")

	# Locomotion / attack calls during death must not interrupt the death clip.
	doll.play(PaperDoll.WALK_CLIP)
	doll.pose(PaperDoll.IDLE_CLIP, 0)
	_expect(not doll.attack(), "PaperDoll.attack() must be rejected while dying.")
	_expect(body.animation == PaperDoll.DEATH_CLIP,
		"play()/pose() must not overwrite the active 'death' clip.")

	# Advance time until death_finished fires (4 frames @ 7.5fps + 0.45s hold ~= 1.0s).
	Engine.time_scale = 8.0
	var saw_puff: bool = false
	var puff_mirrored: bool = false
	for _i: int in 90:
		await process_frame
		for child: Node in doll.get_children():
			if child is OneShotEffect:
				saw_puff = true
				puff_mirrored = child.scale.x < 0.0
		if int(state["finished"]) > 0:
			break
	Engine.time_scale = 1.0

	_expect(saw_puff, "PaperDoll.die() must spawn the Briarwood hero_death_puff on impact.")
	_expect(puff_mirrored, "hero_death_puff must mirror horizontally when facing left.")
	_expect(int(state["finished"]) == 1,
		"PaperDoll.die() must emit death_finished once after clip + hold (got %d)."
		% int(state["finished"]))
	_expect(body.frame == body.sprite_frames.get_frame_count(PaperDoll.DEATH_CLIP) - 1,
		"PaperDoll must hold the final fallen frame after death finishes.")
	var dead_rim: float = float(
		(silhouette.material as ShaderMaterial).get_shader_parameter(&"rim_alpha")
	)
	_expect(is_zero_approx(dead_rim),
		"Silhouette rim_alpha must fade to 0.0 upon death (got %.3f)." % dead_rim)

	# Revive must restore upright locomotion, modulate, motes, and rim_alpha.
	doll.revive()
	await process_frame
	var revived_rim: float = float(
		(silhouette.material as ShaderMaterial).get_shader_parameter(&"rim_alpha")
	)
	_expect(not doll.is_dying(), "PaperDoll.revive() must clear dying state.")
	_expect(doll.modulate == Color.WHITE, "PaperDoll.revive() must restore Color.WHITE modulate.")
	_expect(body.animation != PaperDoll.DEATH_CLIP,
		"PaperDoll.revive() must return from 'death' to locomotion.")
	_expect(motes.visible and motes.is_processing(),
		"PaperDoll.revive() must re-enable RarityMotes.")
	_expect(is_equal_approx(revived_rim, base_rim),
		"PaperDoll.revive() must restore base rim_alpha (%.3f vs %.3f)." % [revived_rim, base_rim])

	doll.free()


func _check_hero_death_lifecycle() -> void:
	var hero: Hero = HERO_SCENE.instantiate()
	root.add_child(hero)
	await process_frame

	var state: Dictionary = {"died": 0, "finished": 0}
	hero.died.connect(func() -> void: state["died"] = int(state["died"]) + 1)
	hero.death_finished.connect(func() -> void: state["finished"] = int(state["finished"]) + 1)

	hero.take_damage(hero.health.maximum + 10.0)
	_expect(hero.is_dead() and int(state["died"]) == 1,
		"Lethal damage must kill Hero and emit died.")

	var doll: PaperDoll = hero.get_node("PaperDoll")
	var body: AnimatedSprite2D = doll.get_node("Silhouette/Body")
	for _i: int in 4:
		await physics_frame
	_expect(body.animation == PaperDoll.DEATH_CLIP,
		"Hero._physics_process must not clobber PaperDoll 'death' back to 'idle'.")

	Engine.time_scale = 8.0
	for _i: int in 90:
		await process_frame
		if int(state["finished"]) > 0:
			break
	Engine.time_scale = 1.0
	_expect(int(state["finished"]) == 1, "Hero must forward PaperDoll.death_finished once.")

	hero.free()


func _check_enemy_death_dissolve_and_puff() -> void:
	for enemy_data: EnemyData in [BAMBOO_DATA, BEAR_DATA]:
		var enemy: Enemy = ENEMY_SCENE.instantiate()
		enemy.data = enemy_data
		root.add_child(enemy)
		await process_frame

		var state: Dictionary = {"died": false}
		enemy.died.connect(func(_e: Enemy) -> void: state["died"] = true)
		enemy.take_damage(enemy.health.maximum + 10.0)
		await process_frame

		var sprite: AnimatedSprite2D = enemy.get_node("Sprite")
		_expect(bool(state["died"]), "Enemy '%s' must emit died on lethal hit." % enemy_data.id)
		_expect(not sprite.is_playing(),
			"Enemy '%s' walk animation must pause on death." % enemy_data.id)
		_expect(sprite.material is ShaderMaterial,
			"Enemy '%s' must attach the Briarwood dissolve ShaderMaterial on death." % enemy_data.id)
		var has_puff: bool = false
		for child: Node in enemy.get_children():
			if child is OneShotEffect:
				has_puff = true
				break
		_expect(has_puff,
			"Enemy '%s' must spawn EnemyDeathPuff on death." % enemy_data.id)

		# Verify dissolve finishes and enemy frees itself cleanly.
		Engine.time_scale = 8.0
		for _i: int in 60:
			await process_frame
			if not is_instance_valid(enemy):
				break
		Engine.time_scale = 1.0
		_expect(not is_instance_valid(enemy),
			"Enemy '%s' must queue_free() after dissolve and puff finish." % enemy_data.id)


func _make_armour(pool_id: StringName, rarity_id: StringName) -> ArmourItem:
	var armour: ArmourItem = ArmourItem.new()
	armour.pool = pool_id
	armour.hat_id = 1
	armour.shirt_id = 1
	armour.pants_id = 1
	armour.rarity = rarity_id
	return armour


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
