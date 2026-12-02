class_name Hub
extends Control
## The selected hero's home screen: the hero standing in a warm glow between
## their four equipment slots on the left, their stats beneath, and their
## inventory on the right.
##
## Items move between the inventory and the slots by drag-and-drop, by a
## right-click menu, or by activating a cell with Enter, Space or a
## double-click. Changes go through HeroData's own methods and are reported
## with hero_changed; the hub never loads or saves, the screen owner does.
## The stats panel under the hero follows every change, and leaving the hub
## with free points still waiting to be applied asks what to do with them.
## Advancing is done from the class under the hero's name: it opens a dialog of
## the classes the hero can become; the choice goes
## through HeroData.advance_to() and is reported with hero_changed like any
## other edit. Skills swaps the inventory for the skill tree, where skill points
## are spent and the skill a run starts with is chosen. The gold count is a
## button too: it opens the store, which leads on to the gacha. Carried items
## can be sold from their right-click menu, with a confirmation for the
## rarer ones. Runs standalone with an unselected portrait.

signal quest_requested(quest: QuestPicker.QuestType)
signal change_hero_requested
signal store_requested
## The shown hero's equipment, inventory or stats changed and should be saved.
signal hero_changed

enum MenuAction { EQUIP, UNEQUIP, SELL }

## Selling an item of this rarity or a rarer one asks first. By order, so it
## follows RarityData.order: 2 is Rare.
const CONFIRM_SELL_FROM_ORDER: int = 2

## Stage height in unscaled doll pixels: fits the hero and tallest hat plus the
## dais below the feet while leaving room for the 36px class badge and stats tray.
const STAGE_HEIGHT: float = 56.0
## Distance from the stage's bottom edge to the hero's feet, in doll pixels.
const FEET_MARGIN: float = 9.0
## Tint of the gold chip's wood while the mouse is over it.
const GOLD_HOVER_TINT: Color = Color(1.3, 1.25, 1.15)

## Whole-number scale keeps the pixel art crisp. 3x leaves no room for the
## stats panel under the hero on 360 lines.
@export_range(1, 3) var doll_scale: int = 2
## One inventory cell, instanced once for every item the hero can carry.
@export var item_cell_scene: PackedScene

var _hero: HeroData = null
var _equipment_cells: Array[ItemCell] = []
var _inventory_cells: Array[ItemCell] = []
var _menu_cell: ItemCell = null
## The item the sell confirmation is about.
var _sale_item: EquipmentItem = null
## What to do once the player has said what happens to waiting stat points.
var _after_leave_choice: Callable = Callable()

@onready var _stage: Control = %Stage
@onready var _doll_anchor: Node2D = %DollAnchor
@onready var _doll: PaperDoll = %PaperDoll
@onready var _name_label: Label = %NameLabel
@onready var _info_tag: ClassTag = %InfoTag
@onready var _gold_label: Label = %GoldLabel
@onready var _gold_chip: PanelContainer = %GoldChip
@onready var _gold_button: Button = %GoldButton
@onready var _exp_label: Label = %ExpLabel
@onready var _count_label: Label = %CountLabel
@onready var _inventory_grid: GridContainer = %InventoryGrid
@onready var _item_menu: PopupMenu = %ItemMenu
@onready var _weapon_slot: ItemCell = %WeaponSlot
@onready var _armour_slot: ItemCell = %ArmourSlot
@onready var _boots_slot: ItemCell = %BootsSlot
@onready var _accessory_slot: ItemCell = %AccessorySlot
@onready var _stats_panel: StatsPanel = %StatsPanel
@onready var _hub_content: MarginContainer = $Margin
@onready var _quest_button: Button = %QuestButton
@onready var _quest_picker: QuestPicker = %QuestPicker
@onready var _change_hero_button: Button = %ChangeHeroButton
@onready var _inventory_button: Button = %InventoryButton
@onready var _skills_button: Button = %SkillsButton
@onready var _confirm_dialog: ConfirmDialog = %ConfirmDialog
@onready var _sell_dialog: ConfirmDialog = %SellDialog
@onready var _advance_dialog: AdvanceDialog = %AdvanceDialog
@onready var _skills_view: SkillTreePanel = %SkillsView
@onready var _reset_dialog: ConfirmDialog = %ResetDialog
@onready var _inventory_content: VBoxContainer = %Content


func _ready() -> void:
	_doll_anchor.scale = Vector2.ONE * doll_scale
	_stage.custom_minimum_size.y = STAGE_HEIGHT * doll_scale
	_stage.resized.connect(_place_doll)
	_quest_button.pressed.connect(_on_quest_pressed)
	_quest_picker.closed.connect(_on_quest_picker_closed)
	_quest_picker.quest_chosen.connect(_on_quest_chosen)
	_change_hero_button.pressed.connect(_on_change_hero_pressed)
	_gold_button.pressed.connect(_on_store_pressed)
	_gold_button.mouse_entered.connect(_set_gold_hover.bind(true))
	_gold_button.mouse_exited.connect(_set_gold_hover.bind(false))
	_info_tag.pressed.connect(_on_advance_pressed)
	_advance_dialog.class_chosen.connect(_on_class_chosen)
	_advance_dialog.closed.connect(_focus_class_tag)
	_inventory_button.pressed.connect(_on_inventory_pressed)
	_skills_button.pressed.connect(_on_skills_pressed)
	_sell_dialog.confirmed.connect(_on_sale_confirmed)
	_sell_dialog.cancelled.connect(_on_sale_cancelled)
	_skills_view.hero_changed.connect(_on_hero_edited)
	_skills_view.reset_requested.connect(_on_reset_requested)
	_reset_dialog.confirmed.connect(_skills_view.reset_confirmed)
	_item_menu.id_pressed.connect(_on_menu_id_pressed)
	_stats_panel.points_applied.connect(_on_points_applied)
	_confirm_dialog.confirmed.connect(_on_leave_apply_chosen)
	_confirm_dialog.cancelled.connect(_on_leave_discard_chosen)

	_equipment_cells = [_weapon_slot, _armour_slot, _boots_slot, _accessory_slot]
	for cell: ItemCell in _equipment_cells:
		cell.locked = not HeroData.supports_slot(cell.slot)
		_connect_cell(cell)

	_place_doll()
	_refresh()
	_focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_leave(_request_change_hero)


## Can be called before ready, or when updating the visible hero.
func show_hero(hero: HeroData) -> void:
	if hero == null:
		push_error("Hub: cannot display an empty hero.")
		return
	_hero = hero
	if is_node_ready():
		_refresh()
		_focus_default()


## Make the grid hold exactly as many cells as the hero can carry, which grows
## when they buy inventory upgrades.
func _sync_inventory_cells() -> void:
	if item_cell_scene == null:
		push_error("Hub: item_cell_scene must be wired to show the inventory.")
		return
	var wanted: int = _hero.inventory_capacity() if _hero != null else HeroData.BASE_INVENTORY_SIZE
	while _inventory_cells.size() > wanted:
		var extra: ItemCell = _inventory_cells.pop_back()
		_inventory_grid.remove_child(extra)
		extra.queue_free()
	while _inventory_cells.size() < wanted:
		var node: Node = item_cell_scene.instantiate()
		if node is not ItemCell:
			push_error("Hub: item_cell_scene must have an ItemCell root.")
			node.free()
			return
		var cell: ItemCell = node
		_inventory_grid.add_child(cell)
		_connect_cell(cell)
		_inventory_cells.append(cell)


func _connect_cell(cell: ItemCell) -> void:
	cell.activated.connect(_on_cell_activated)
	cell.context_requested.connect(_on_cell_context_requested)
	cell.item_dropped.connect(_on_cell_item_dropped)


func _refresh() -> void:
	_quest_button.disabled = _hero == null
	_stats_panel.show_hero(_hero)
	_refresh_items()
	_refresh_advance_cue()
	_refresh_skills_button()
	if _hero != null and _skills_view.visible:
		_skills_view.show_hero(_hero)
	if _hero == null:
		_name_label.text = "No hero selected"
		_info_tag.show_text("Choose a hero to start")
		_gold_label.text = "--"
		_exp_label.text = "--"
		_doll.wear_armour(null)
		_doll.wear_boots(null)
		_doll.wield(null)
		return

	var hero_class: ClassData = _hero.class_data()
	var class_text: String = (
		hero_class.display_name if hero_class != null else String(_hero.class_id)
	)
	_name_label.text = _hero.hero_name
	_info_tag.show_text("Lv %d  %s" % [_hero.level, class_text], hero_class)
	_gold_label.text = str(_hero.gold)
	var progress: Vector2i = Levelling.progress(_hero.experience)
	_exp_label.text = "MAX" if progress.y == 0 else "%d/%d" % [progress.x, progress.y]
	_doll.wear_armour(_hero.armour)
	_doll.wear_boots(_hero.boots)
	_doll.wield(_hero.weapon)


## The class tag is only a button when there is something to advance into, and
## shows an exclamation mark when the hero can take a class right now.
func _refresh_advance_cue() -> void:
	var options: Array[ClassData] = []
	if _hero != null:
		options = _hero.advancement_options()
	var ready_now: bool = false
	for option: ClassData in options:
		if _hero.can_advance_to(option):
			ready_now = true
			break
	_info_tag.show_action(
		not options.is_empty(),
		ready_now,
		"Choose a new class" if ready_now else "Advance to a new class",
	)


## Marked with an exclamation mark and a glow when there are skill points to
## spend, until the skill tree is open.
func _refresh_skills_button() -> void:
	var points: int = _hero.unspent_skill_points if _hero != null else 0
	_skills_button.disabled = _hero == null
	_inventory_button.disabled = _hero == null
	_skills_button.text = "SKILLS!" if points > 0 else "SKILLS"
	AttentionPulse.set_active(_skills_button, points > 0 and not _skills_view.visible)


func _refresh_items() -> void:
	_sync_inventory_cells()
	for cell: ItemCell in _equipment_cells:
		cell.item = _hero.equipped(cell.slot) if _hero != null else null

	var carried: Array[EquipmentItem] = []
	if _hero != null:
		carried = _hero.inventory
	for i in _inventory_cells.size():
		_inventory_cells[i].item = carried[i] if i < carried.size() else null

	_count_label.text = "%d/%d" % [carried.size(), _inventory_cells.size()]
	var full: bool = carried.size() >= _inventory_cells.size()
	_count_label.theme_type_variation = &"AccentLabel" if full else &"MutedLabel"


func _focus_default() -> void:
	if _hero == null:
		_change_hero_button.grab_focus()
	else:
		_quest_button.grab_focus()


## The gold chip is the store's click target, so the whole chip brightens under
## the mouse, as an item cell does.
func _set_gold_hover(hovered: bool) -> void:
	if not hovered:
		_gold_chip.remove_theme_stylebox_override(&"panel")
		return
	var box: StyleBoxTexture = _gold_chip.get_theme_stylebox(&"panel").duplicate()
	box.modulate_color = GOLD_HOVER_TINT
	_gold_chip.add_theme_stylebox_override(&"panel", box)


func _focus_class_tag() -> void:
	if _info_tag.focus_mode == Control.FOCUS_NONE:
		_focus_default()
	else:
		_info_tag.grab_focus()


func _place_doll() -> void:
	_doll_anchor.position = Vector2(
		roundf(_stage.size.x * 0.5), roundf(_stage.size.y - FEET_MARGIN * doll_scale)
	)


func _equip(item: EquipmentItem) -> void:
	if _hero == null or not _hero.can_equip(item):
		return
	if _hero.equip(item):
		_on_hero_edited()


## Refused quietly when the inventory is full; the count shows why.
func _unequip(slot: EquipmentItem.Slot) -> void:
	if _hero == null or not _hero.can_unequip(slot):
		return
	if _hero.unequip(slot):
		_on_hero_edited()


func _on_hero_edited() -> void:
	_refresh()
	hero_changed.emit()


func _on_cell_activated(cell: ItemCell) -> void:
	if cell.is_equipment_slot:
		_unequip(cell.slot)
	else:
		_equip(cell.item)


func _on_cell_context_requested(cell: ItemCell) -> void:
	if _hero == null or cell.item == null:
		return
	_menu_cell = cell
	_item_menu.clear()
	if cell.is_equipment_slot:
		_item_menu.add_item("Unequip", MenuAction.UNEQUIP)
		_item_menu.set_item_disabled(0, not _hero.can_unequip(cell.slot))
		if _hero.is_inventory_full():
			_item_menu.set_item_tooltip(0, "Inventory full")
	else:
		_item_menu.add_item("Equip", MenuAction.EQUIP)
		_item_menu.set_item_disabled(0, not _hero.can_equip(cell.item))
		_item_menu.add_item(
			"Sell for %d gold" % StoreCatalog.sell_price_of(cell.item), MenuAction.SELL
		)
	_item_menu.reset_size()
	_item_menu.popup(Rect2i(Vector2i(get_global_mouse_position()), Vector2i.ZERO))


func _on_menu_id_pressed(id: int) -> void:
	var cell: ItemCell = _menu_cell
	_menu_cell = null
	if cell == null:
		return
	match id:
		MenuAction.EQUIP:
			_equip(cell.item)
		MenuAction.UNEQUIP:
			_unequip(cell.slot)
		MenuAction.SELL:
			_ask_to_sell(cell.item)


## Sell `item` at once, or after asking when it is a rare one.
func _ask_to_sell(item: EquipmentItem) -> void:
	if _hero == null or not _hero.can_sell(item):
		return
	var rarity: RarityData = item.get_rarity()
	if rarity == null or rarity.order < CONFIRM_SELL_FROM_ORDER:
		_sell(item)
		return
	_sale_item = item
	_sell_dialog.open(
		"Sell %s %s for %d gold?" % [
			rarity.display_name, item.get_display_name(), StoreCatalog.sell_price_of(item)
		],
		"SELL",
		"KEEP",
	)


func _sell(item: EquipmentItem) -> void:
	if _hero.sell_item(item) > 0:
		_on_hero_edited()


func _on_sale_confirmed() -> void:
	var item: EquipmentItem = _sale_item
	_sale_item = null
	if item != null and _hero != null and _hero.can_sell(item):
		_sell(item)


func _on_sale_cancelled() -> void:
	_sale_item = null


## A drop onto a slot wears the item. A drop onto an inventory cell takes the
## slot's item off, swapping it with the cell's item when there is one.
func _on_cell_item_dropped(cell: ItemCell, item: EquipmentItem) -> void:
	if cell.is_equipment_slot:
		_equip(item)
	elif cell.item != null:
		_equip(cell.item)
	else:
		_unequip(item.get_slot())


func _on_quest_pressed() -> void:
	_hub_content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_quest_picker.open()


func _on_quest_picker_closed() -> void:
	_hub_content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_quest_button.grab_focus()


func _on_quest_chosen(quest: QuestPicker.QuestType) -> void:
	_on_quest_picker_closed()
	_leave(_request_quest.bind(quest))


func _on_change_hero_pressed() -> void:
	_leave(_request_change_hero)


func _on_store_pressed() -> void:
	_leave(_request_store)


func _on_advance_pressed() -> void:
	if _hero == null:
		return
	var note: String = ""
	if _stats_panel.has_pending():
		note = "Apply your waiting stat points first: only spent points count."
	_advance_dialog.open(_hero, note)


func _on_inventory_pressed() -> void:
	_show_skills(false)


func _on_skills_pressed() -> void:
	_show_skills(true)


## Show the skill tree or the inventory in the same panel.
func _show_skills(showing: bool) -> void:
	if _hero == null or _skills_view.visible == showing:
		return
	_skills_view.visible = showing
	_inventory_content.visible = not showing
	_refresh()
	if showing:
		_skills_view.focus_selected()


func _on_reset_requested(cost: int) -> void:
	_reset_dialog.open(
		"Take back every skill point for %d gold? Skills go back to level 1." % cost,
		"RESET",
		"CANCEL",
	)


func _on_class_chosen(class_id: StringName) -> void:
	if _hero == null or not _hero.advance_to(class_id):
		return
	_on_hero_edited()
	_focus_default()


func _request_store() -> void:
	store_requested.emit()


func _request_quest(quest: QuestPicker.QuestType) -> void:
	quest_requested.emit(quest)


func _request_change_hero() -> void:
	change_hero_requested.emit()


func _on_points_applied() -> void:
	hero_changed.emit()


## Run `action` now, or once the player has chosen what happens to stat points
## they have staged but not applied.
func _leave(action: Callable) -> void:
	if _hero == null or not _stats_panel.has_pending():
		action.call()
		return
	_after_leave_choice = action
	var count: int = _stats_panel.pending_total()
	_confirm_dialog.open(
		"Apply %d stat point%s before leaving?" % [count, "" if count == 1 else "s"],
		"APPLY",
		"DISCARD"
	)


func _on_leave_apply_chosen() -> void:
	_stats_panel.apply()
	_finish_leave()


func _on_leave_discard_chosen() -> void:
	_stats_panel.discard()
	_finish_leave()


func _finish_leave() -> void:
	var action: Callable = _after_leave_choice
	_after_leave_choice = Callable()
	if action.is_valid():
		action.call()
