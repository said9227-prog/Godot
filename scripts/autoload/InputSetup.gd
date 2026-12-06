extends Node
## Registers keyboard/gamepad actions at boot. Touch input is handled by the HUD,
## these bindings exist so the project is fully playable in the desktop editor.

const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"fire": [KEY_SPACE],
	"aim": [KEY_SHIFT],
	"reload": [KEY_R],
	"crouch": [KEY_C, KEY_CTRL],
	"prone": [KEY_Z],
	"jump": [KEY_SPACE],
	"switch_weapon": [KEY_Q, KEY_TAB],
	"pause": [KEY_ESCAPE],
	"interact": [KEY_E],
	"zoom_toggle": [KEY_V],
	"toggle_language": [KEY_L],
}


func _ready() -> void:
	_register()


func _register() -> void:
	for action in ACTIONS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var keys: Array = ACTIONS[action]
		for k in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			ev.keycode = k
			InputMap.action_add_event(action, ev)
	# Mouse buttons for the editor build.
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("fire", mb)
	var mb2 := InputEventMouseButton.new()
	mb2.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("aim", mb2)
