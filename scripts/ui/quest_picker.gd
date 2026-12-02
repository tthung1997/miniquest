class_name QuestPicker
extends Control
## Shows the quest choices over the hub without leaving it until a pick is made.

signal quest_chosen(quest: QuestType)
signal closed

enum QuestType { ARENA, PLATFORMER }

@onready var _arena_button: Button = %ArenaButton
@onready var _platformer_button: Button = %PlatformerButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_arena_button.pressed.connect(_choose.bind(QuestType.ARENA))
	_platformer_button.pressed.connect(_choose.bind(QuestType.PLATFORMER))
	_back_button.pressed.connect(_close)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func open() -> void:
	show()
	_arena_button.grab_focus()


func _choose(quest: QuestType) -> void:
	hide()
	quest_chosen.emit(quest)


func _close() -> void:
	hide()
	closed.emit()
