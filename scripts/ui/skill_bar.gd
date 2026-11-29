class_name SkillBar
extends PanelContainer
## The run's skill bar dock: an ornate Slate & Brass frame holding the
## auto-cast switch and one SkillSlot per skill the hero carries in key order.
## Slots are rebuilt whenever it is shown a new set. The switch only asks;
## whoever owns the skills decides, and tells the bar via show_auto_cast().

## The player pressed the auto-cast switch.
signal auto_cast_toggle_requested

## One SkillSlot per carried skill.
@export var slot_scene: PackedScene

var _slots: Array[SkillSlot] = []

@onready var _row: HBoxContainer = %Row
@onready var _auto_button: Button = %AutoButton


func _ready() -> void:
	_auto_button.pressed.connect(auto_cast_toggle_requested.emit)


## Show whether skills cast themselves.
func show_auto_cast(enabled: bool) -> void:
	_auto_button.text = "AUTO" if enabled else "MAN"
	_auto_button.set_pressed_no_signal(enabled)


## Show `skills`, replacing whatever was shown.
func show_skills(skills: Array[HeldSkill]) -> void:
	if slot_scene == null:
		push_error("SkillBar: slot_scene must be wired to show skills.")
		return
	for slot: SkillSlot in _slots:
		slot.queue_free()
	_slots.clear()
	for i: int in skills.size():
		var node: Node = slot_scene.instantiate()
		if node is not SkillSlot:
			push_error("SkillBar: slot_scene must have a SkillSlot root.")
			node.free()
			return
		var slot: SkillSlot = node
		_row.add_child(slot)
		slot.show_skill(skills[i], i + 1)
		_slots.append(slot)
