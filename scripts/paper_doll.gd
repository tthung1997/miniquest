class_name PaperDoll
extends Node2D
## A body with equipment layers drawn over it, all driven from one clock.
##
## The art is drawn in side view facing right; facing left flips every layer.
## Only the body plays its animation. Each equipment layer copies the body's
## clip and frame index, so no layer can drift out of step with the pose
## beneath it. The weapon layer is drawn last, in front of everything; its art
## redraws the near fist over the grip so the hand holds it. Has no input or
## physics of its own, so it can be shown anywhere a hero needs to be seen,
## from the arena to a menu portrait.
##
## On attack, the body plays its weapon-family attack clip (`attack_sword`,
## `attack_crossbow`, or `attack_wand`) while armour, boots, and the weapon's
## aligned `attack` clip follow frame-for-frame on the body's clock; locomotion
## resumes automatically when the swing finishes. If a rig lacks a body attack
## clip for a weapon family, the weapon falls back to playing its own attack
## clip positioned via `hand_offsets`.

## The held weapon's attack reached its release frame: the moment its effect
## appears and any projectile should leave.
signal attack_released
## The doll has fallen and lain still for a moment after die(): whoever waits
## on the death can move on.
signal death_finished

const IDLE_CLIP: StringName = &"idle"
const WALK_CLIP: StringName = &"walk"
const ATTACK_CLIP: StringName = &"attack"
const ATTACK_PREFIX: String = "attack_"
## Hurt and death are effects on the whole doll, not body frames, so every layer
## goes through them together without being redrawn (DESIGN.md section 9.2).
const HURT_TINT: Color = Color(1.0, 0.3, 0.3)
const HURT_TIME: float = 0.2
## Seconds spent toppling over, and then lying still before death_finished.
const FALL_TIME: float = 0.45
const FALL_HOLD: float = 0.4

## Where the near hand is on each frame of each body clip, in pixels relative
## to the idle pose, facing right. Used as a fallback when a rig has no body
## attack clip for the held weapon's family.
@export var hand_offsets: Dictionary[StringName, PackedVector2Array] = {}

var _facing_right: bool = true
var _layers: Array[AnimatedSprite2D] = []
var _armour: ArmourItem = null
var _boots: BootsItem = null
var _weapon: WeaponItem = null
var _locomotion_clip: StringName = IDLE_CLIP
var _attacking: bool = false
var _body_attack_clip: StringName = &""
var _released: bool = false
var _weapon_base_offset: Vector2 = Vector2.ZERO
var _glow_rarity: RarityData = null
var _silhouette_material: ShaderMaterial = null
var _silhouette_pixel_scale: Vector2 = Vector2.ZERO
var _dying: bool = false
var _hurt_tween: Tween = null
var _death_tween: Tween = null

@onready var _motes: RarityMotes = $RarityMotes
@onready var _silhouette: CanvasGroup = $Silhouette
@onready var _body: AnimatedSprite2D = $Silhouette/Body
@onready var _equipment: Node2D = $Silhouette/Equipment
@onready var _hat: AnimatedSprite2D = $Silhouette/Equipment/Hat
@onready var _shirt: AnimatedSprite2D = $Silhouette/Equipment/Shirt
@onready var _pants: AnimatedSprite2D = $Silhouette/Equipment/Pants
@onready var _boots_layer: AnimatedSprite2D = $Silhouette/Equipment/Boots
@onready var _weapon_layer: AnimatedSprite2D = $Weapon


func _ready() -> void:
	_collect_layers()
	_weapon_base_offset = _weapon_layer.offset
	_body.play(_locomotion_clip)

	# Copy the body's frame on its own change signals rather than polling in
	# _process: a poll reads whatever the body had when this node last ran,
	# which lags by a frame whenever tree order puts the doll first.
	_body.frame_changed.connect(_sync_layers)
	_body.animation_changed.connect(_sync_layers)
	_body.animation_finished.connect(_on_body_animation_finished)
	_weapon_layer.frame_changed.connect(_on_weapon_frame_changed)
	_weapon_layer.animation_finished.connect(_on_weapon_animation_finished)
	get_viewport().size_changed.connect(_sync_silhouette_scale)
	_apply_armour()
	_apply_boots()
	_apply_weapon()
	_refresh_rarity_effect()
	_sync_layers()
	_sync_silhouette_scale.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_sync_silhouette_scale()


## Show `item`'s rolled pieces, or clear all three armour layers when null.
## Safe to call before the doll enters the tree; it is applied on ready.
func wear_armour(item: ArmourItem) -> void:
	_armour = item
	if is_node_ready():
		_apply_armour()
		_refresh_rarity_effect()
		_sync_layers()


## Show `item` over the feet, or bare feet when null. Safe to call before
## ready.
func wear_boots(item: BootsItem) -> void:
	_boots = item
	if is_node_ready():
		_apply_boots()
		_refresh_rarity_effect()
		_sync_layers()


## Hold `item`, or empty the hand when null. Safe to call before ready.
## Changing weapon cuts short any attack in progress.
func wield(item: WeaponItem) -> void:
	_weapon = item
	if is_node_ready():
		_end_attack()
		_apply_weapon()
		_sync_layers()


## Play `clip` on the body; the equipment layers follow it. Calling this during
## a body attack updates the locomotion clip to resume once the attack finishes
## without cancelling the swing mid-frame.
func play(clip: StringName) -> void:
	_locomotion_clip = clip
	if _attacking and _body_attack_clip != &"":
		return
	if _body.animation != clip or not _body.is_playing():
		_body.play(clip)


## Hold a locomotion frame without desynchronizing the worn equipment.
func pose(clip: StringName, frame: int) -> void:
	if _attacking:
		return
	_body.play(clip)
	_body.pause()
	_body.set_frame_and_progress(frame, 0.0)
	_sync_layers()


## Play the held weapon's attack once, from the start. When the body carries a
## matching `attack_<family>` clip, the entire rig (body, armour, boots, weapon)
## plays on the body's clock and resumes locomotion when finished. Returns false
## and does nothing when no weapon is held or it has no attack clip.
func attack() -> bool:
	var weapon: WeaponData = _held_weapon()
	if weapon == null:
		return false
	var frames: SpriteFrames = _weapon_layer.sprite_frames
	if frames == null or not frames.has_animation(ATTACK_CLIP):
		push_warning("PaperDoll: weapon '%s' has no %s clip." % [weapon.id, ATTACK_CLIP])
		return false

	_attacking = true
	_released = false
	var body_clip: StringName = StringName(ATTACK_PREFIX + String(weapon.family))
	var body_frames: SpriteFrames = _body.sprite_frames
	if body_frames != null and body_frames.has_animation(body_clip):
		_body_attack_clip = body_clip
		_weapon_layer.stop()
		_weapon_layer.offset = _weapon_base_offset
		# stop() rewinds, so a new attack restarts even if the last one is running.
		_body.stop()
		_body.play(body_clip)
		_sync_layers()
		_check_release()
		return true

	_body_attack_clip = &""
	_weapon_layer.stop()
	_weapon_layer.play(ATTACK_CLIP)
	_place_weapon()
	_check_release()
	return true


func is_attacking() -> bool:
	return _attacking


## Flash the whole doll red, as a hit lands. Ignored once it is dying.
func hurt() -> void:
	if _dying:
		return
	_kill_tweens()
	modulate = HURT_TINT
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(self, "modulate", Color.WHITE, HURT_TIME)


## Topple the doll backwards, away from the way it faces, then hold there and
## emit death_finished. It stays down until revive().
func die() -> void:
	if _dying:
		return
	_dying = true
	_end_attack()
	play(IDLE_CLIP)
	_kill_tweens()
	_motes.set_rarity(null)
	modulate = Color.WHITE
	var fallen: float = -PI / 2.0 if _facing_right else PI / 2.0
	_death_tween = create_tween()
	_death_tween.tween_property(self, "rotation", fallen, FALL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.tween_interval(FALL_HOLD)
	_death_tween.tween_callback(death_finished.emit)


func is_dying() -> bool:
	return _dying


## Stand the doll back up after die(), or cut a hurt flash short.
func revive() -> void:
	_kill_tweens()
	_dying = false
	rotation = 0.0
	modulate = Color.WHITE
	if is_node_ready():
		_refresh_rarity_effect()


## Where the held weapon's attack effect or projectile appears, in this doll's
## space, for the current facing and body frame.
func get_release_position() -> Vector2:
	var weapon: WeaponData = _held_weapon()
	if weapon == null:
		return Vector2.ZERO
	if _attacking and _body_attack_clip != &"":
		return _mirror(weapon.release_point)
	return _mirror(weapon.release_point + _hand_offset())


func set_facing_right(facing_right: bool) -> void:
	if facing_right == _facing_right:
		return
	_facing_right = facing_right
	_body.flip_h = not _facing_right
	for layer: AnimatedSprite2D in _layers:
		layer.flip_h = not _facing_right
	if _attacking and _body_attack_clip == &"":
		_place_weapon()


func is_facing_right() -> bool:
	return _facing_right


## Equipment layers are whatever AnimatedSprite2D nodes sit under Equipment
## inside the composited Silhouette, plus the top-level Weapon layer drawn
## above it.
func _collect_layers() -> void:
	_layers.clear()
	for child: Node in _equipment.get_children():
		if child is AnimatedSprite2D:
			_register_layer(child)
	_register_layer(_weapon_layer)


func _register_layer(layer: AnimatedSprite2D) -> void:
	# Layers must not run their own clock, or they drift against the body.
	layer.stop()
	layer.flip_h = not _facing_right
	_layers.append(layer)


func _kill_tweens() -> void:
	if _hurt_tween != null:
		_hurt_tween.kill()
	if _death_tween != null:
		_death_tween.kill()


func _apply_armour() -> void:
	if _armour == null:
		_hat.sprite_frames = null
		_shirt.sprite_frames = null
		_pants.sprite_frames = null
		return
	_hat.sprite_frames = _armour.frames_for(ArmourItem.Piece.HAT)
	_shirt.sprite_frames = _armour.frames_for(ArmourItem.Piece.SHIRT)
	_pants.sprite_frames = _armour.frames_for(ArmourItem.Piece.PANTS)


func _apply_boots() -> void:
	_boots_layer.sprite_frames = _boots.frames() if _boots != null else null


func _apply_weapon() -> void:
	_weapon_layer.sprite_frames = _weapon.frames() if _weapon != null else null
	var outline: Material = null
	if _weapon != null:
		outline = _weapon.get_rarity().get_outline_material()
	# The weapon sits above the composited silhouette and keeps its own
	# rarity outline independent of worn armour and boots.
	_weapon_layer.material = outline


## Rim the composited hero silhouette (body, armour, boots) in the highest
## worn non-weapon rarity's colour, adding rising pixel motes on pulsing tiers.
func _refresh_rarity_effect() -> void:
	var best: RarityData = null
	for item: EquipmentItem in [_armour, _boots]:
		if item == null:
			continue
		var rarity: RarityData = item.get_rarity()
		if best == null or rarity.order > best.order:
			best = rarity
	var glows: bool = best != null and best.glow_strength > 0.0
	if glows:
		if best != _glow_rarity or _silhouette_material == null:
			_silhouette_material = best.create_silhouette_material()
			_silhouette.material = _silhouette_material
			_silhouette_pixel_scale = Vector2.ZERO
		_glow_rarity = best
		set_notify_transform(_silhouette_material != null)
		_sync_silhouette_scale()
		_motes.set_rarity(null if _dying else best)
	else:
		_glow_rarity = null
		_silhouette_material = null
		_silhouette.material = null
		_silhouette_pixel_scale = Vector2.ZERO
		set_notify_transform(false)
		_motes.set_rarity(null)


## Keep the silhouette shader's 1-doll-pixel step aligned to the actual screen
## pixel scale across 1x arena, 2x menus, and window stretching.
func _sync_silhouette_scale() -> void:
	if _silhouette_material == null or not is_inside_tree():
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var to_screen: Transform2D = (
		viewport.get_final_transform() * _silhouette.get_global_transform_with_canvas()
	)
	var scale_px: Vector2 = Vector2(to_screen.x.length(), to_screen.y.length())
	if scale_px.x <= 0.0 or scale_px.y <= 0.0:
		return
	if not scale_px.is_equal_approx(_silhouette_pixel_scale):
		_silhouette_pixel_scale = scale_px
		_silhouette_material.set_shader_parameter(&"pixel_scale", scale_px)


func _sync_layers() -> void:
	for layer: AnimatedSprite2D in _layers:
		if layer.sprite_frames == null:
			continue
		if _attacking and layer == _weapon_layer:
			if _body_attack_clip != &"":
				var count: int = layer.sprite_frames.get_frame_count(ATTACK_CLIP)
				layer.animation = ATTACK_CLIP
				layer.frame = mini(_body.frame, maxi(count - 1, 0))
				layer.offset = _weapon_base_offset
			continue
		if not layer.sprite_frames.has_animation(_body.animation):
			push_warning(
				"PaperDoll: equipment layer '%s' has no clip '%s'."
				% [layer.name, _body.animation]
			)
			continue
		layer.animation = _body.animation
		layer.frame = _body.frame
	if _attacking:
		if _body_attack_clip != &"":
			_check_release()
		else:
			_place_weapon()


func _held_weapon() -> WeaponData:
	return _weapon.data() if _weapon != null else null


## Keep the attack clip in the fist as the body's frame moves the hand.
func _place_weapon() -> void:
	_weapon_layer.offset = _weapon_base_offset + _mirror(_hand_offset())


func _hand_offset() -> Vector2:
	var offsets: PackedVector2Array = hand_offsets.get(_body.animation, PackedVector2Array())
	if _body.frame >= offsets.size():
		push_warning(
			"PaperDoll: no hand offset for %s frame %d." % [_body.animation, _body.frame]
		)
		return Vector2.ZERO
	return offsets[_body.frame]


## `point`, drawn facing right, as it appears for the current facing.
func _mirror(point: Vector2) -> Vector2:
	return point if _facing_right else Vector2(-point.x, point.y)


func _on_weapon_frame_changed() -> void:
	if _attacking and _body_attack_clip == &"":
		_check_release()


func _on_body_animation_finished() -> void:
	if _attacking and _body_attack_clip != &"" and _body.animation == _body_attack_clip:
		_end_attack()


func _on_weapon_animation_finished() -> void:
	if _attacking and _body_attack_clip == &"":
		_end_attack()


func _check_release() -> void:
	var weapon: WeaponData = _held_weapon()
	var current_frame: int = (
		_body.frame if _body_attack_clip != &"" else _weapon_layer.frame
	)
	if _released or weapon == null or current_frame < weapon.release_frame:
		return
	_released = true

	if weapon.attack_effect != null:
		var at: Vector2 = get_release_position()
		_add_attack_effect(weapon, at, _facing_right)
		if weapon.attack_style == WeaponData.AttackStyle.MELEE:
			_add_attack_effect(weapon, Vector2(-at.x, at.y), not _facing_right)
	attack_released.emit()


func _add_attack_effect(weapon: WeaponData, at: Vector2, facing_right: bool) -> void:
	var effect: Node = weapon.attack_effect.instantiate()
	if effect is not Node2D:
		push_error("PaperDoll: attack effect of '%s' is not a Node2D." % weapon.id)
		effect.free()
		return
	effect.position = at
	if not facing_right:
		effect.scale.x = -1.0
	add_child(effect)


## Return the rig to its locomotion clip, whether the attack ran out or was cut
## short.
func _end_attack() -> void:
	if not _attacking:
		return
	var was_body_attack: bool = _body_attack_clip != &""
	_attacking = false
	_body_attack_clip = &""
	_weapon_layer.stop()
	_weapon_layer.offset = _weapon_base_offset
	if was_body_attack:
		_body.play(_locomotion_clip)
	_sync_layers()
