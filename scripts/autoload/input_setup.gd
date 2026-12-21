extends Node
## Autoload: the one place that defines player input actions.
## Game code asks "was board_tap pressed?" and never checks mouse buttons itself.
## A finger tap on a phone arrives as a left click (emulate_mouse_from_touch is on by default).

const BOARD_TAP := &"board_tap"


func _ready() -> void:
	_add_mouse_action(BOARD_TAP, MOUSE_BUTTON_LEFT)


func _add_mouse_action(action: StringName, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)
