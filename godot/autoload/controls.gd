extends Node
## Input actions, set up in code so they're easy to read (and to make remappable later).
## Keys match the web game: arrows/WASD move, Space/Up/W/Z jump, Shift/L roll.
## Pads use Godot's built-in Xbox / PlayStation mapping: bottom face button (A / ✕) jumps,
## right face button (B / ○) or the right trigger rolls, the d-pad or left stick moves.
## J/X or the left face button (X / □) hits (hold to charge a heavy), K/C or Y / △ / LB throws,
## Q/I/V or RB / R1 / the left trigger casts the Noor skill.

const DEADZONE := 0.3

func _ready() -> void:
	_add("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add("move_up", [], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("jump", [KEY_SPACE, KEY_UP, KEY_W, KEY_Z], [JOY_BUTTON_A], [])
	_add("dash", [KEY_SHIFT, KEY_L], [JOY_BUTTON_B], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_add("attack", [KEY_J, KEY_X], [JOY_BUTTON_X], [])
	_add("secondary", [KEY_K, KEY_C], [JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER], [])
	_add("skill", [KEY_Q, KEY_I, KEY_V], [JOY_BUTTON_RIGHT_SHOULDER], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_add("map", [KEY_TAB], [JOY_BUTTON_BACK], [])
	_add("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])
	# testing helpers (not in the web game), keyboard only now that the pad buttons fight
	_add("radio", [KEY_N], [JOY_BUTTON_LEFT_STICK], [])
	_add("new_night", [KEY_F2], [], [])
	_add("toggle_lang", [KEY_T], [], [])
	_add("respawn", [KEY_R], [], [])

func _add(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, DEADZONE)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for ax in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = ax[0]
		e.axis_value = ax[1]
		InputMap.action_add_event(action, e)

## "sony", "xbox" or "" (no pad). Same rule as isSony() on the web: Xbox ids are checked first,
## so "Xbox Wireless Controller" is never labelled PlayStation.
func pad_kind() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	var n := Input.get_joy_name(pads[0]).to_lower()
	if n.contains("xbox") or n.contains("xinput") or n.contains("045e"):
		return "xbox"
	if n.contains("playstation") or n.contains("dualshock") or n.contains("dualsense") or n.contains("sony") or n.contains("ps4") or n.contains("ps5") or n.contains("054c"):
		return "sony"
	return "xbox"

## rumble(weak, strong, ms) like the web helper
func rumble(weak: float, strong: float, ms: int) -> void:
	var sv := get_node_or_null("/root/Save")
	if sv and not sv.settings.rumble:
		return
	for p in Input.get_connected_joypads():
		Input.start_joy_vibration(p, weak, strong, ms / 1000.0)
	if OS.has_feature("mobile"):   # phones buzz too (short and only for the strong ones)
		if strong >= 0.5:
			Input.vibrate_handheld(mini(ms, 200), clampf(strong, 0.0, 1.0))
