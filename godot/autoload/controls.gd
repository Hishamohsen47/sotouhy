extends Node
## Input actions, set up in code so they're easy to read (and to make remappable later).
## Keys match the web game: arrows/WASD move, Space/Up/W/Z jump, Shift/L roll.
## Pads use Godot's built-in Xbox / PlayStation mapping: bottom face button (A / ✕) jumps,
## right face button (B / ○) or the right trigger rolls, the d-pad or left stick moves.
## The left and top face buttons use the two weapons. The shoulder buttons cast
## the two Noor skills, and the left trigger throws the carried throwable.

const DEADZONE := 0.3
## The actions the player can rebind on the keyboard in Settings → Controls.
## A rebind replaces the action's main key (its first key); the other keys stay as spares, except a key taken
## by another action, which that action loses. Saved in user://settings.cfg under [keys].
const REBINDABLE := ["move_left", "move_right", "move_down", "jump", "attack", "weapon_alt", "skill", "skill_alt", "secondary", "dash", "map", "pause", "radio", "flask"]
const ACTION_NAME := {
	"move_left": ["Move left", "شمال"], "move_right": ["Move right", "يمين"], "move_down": ["Down (drop, slam)", "تحت (انزل، دبّة)"],
	"jump": ["Jump", "نط"], "attack": ["Weapon 1 (hold: heavy)", "السلاح الأول (اضغط مطوّل للتقيلة)"],
	"weapon_alt": ["Weapon 2 (hold: heavy)", "السلاح التاني (اضغط مطوّل للتقيلة)"], "secondary": ["Throw", "ارمي"],
	"skill": ["Noor skill 1", "مهارة النور الأولى"], "skill_alt": ["Noor skill 2", "مهارة النور التانية"],
	"dash": ["Roll", "دحرجة"], "map": ["Map", "الخريطة"], "pause": ["Pause", "استراحة"],
	"radio": ["Radio station", "محطة الراديو"], "flask": ["Drink health flask", "اشرب قزازة علاج"]}
var _defaults := {}   # action -> its first key at start-up, for "reset"
var _pad_defaults := {}   # action -> its first pad button at start-up
signal keys_changed

func _ready() -> void:
	_setup()
	for a in REBINDABLE:
		_defaults[a] = main_key(a)
		_pad_defaults[a] = main_button(a)
	_load_keys()

func _setup() -> void:
	_add("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add("move_up", [], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("jump", [KEY_SPACE, KEY_UP, KEY_W, KEY_Z], [JOY_BUTTON_A], [])
	_add("dash", [KEY_SHIFT, KEY_L], [JOY_BUTTON_B], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_add("attack", [KEY_J, KEY_X], [JOY_BUTTON_X], [])
	_add("weapon_alt", [KEY_U, KEY_H], [JOY_BUTTON_Y], [])
	_add("secondary", [KEY_K, KEY_C], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_add("skill", [KEY_Q, KEY_I, KEY_V], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_add("skill_alt", [KEY_E, KEY_G], [JOY_BUTTON_LEFT_SHOULDER], [])
	_add("map", [KEY_TAB], [JOY_BUTTON_BACK], [])
	_add("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])
	# testing helpers (not in the web game), keyboard only now that the pad buttons fight
	_add("radio", [KEY_N], [JOY_BUTTON_LEFT_STICK], [])
	_add("flask", [KEY_F], [JOY_BUTTON_RIGHT_STICK], [])
	_add("new_night", [KEY_F2], [], [])
	_add("toggle_lang", [KEY_T], [], [])
	_add("respawn", [KEY_R], [], [])
	# menus: Godot's built-in ui_accept and ui_cancel have no pad buttons, so A (✕) couldn't press a menu button and
	# B (○) couldn't go back. Add them, so every menu works with a controller.
	_pad_ui("ui_accept", JOY_BUTTON_A)
	_pad_ui("ui_cancel", JOY_BUTTON_B)

## the action's main key (a physical keycode), or KEY_NONE
func main_key(action: String) -> int:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return e.physical_keycode
	return KEY_NONE

## the main key's name, for hints ("Space", "J", "Shift")
func key_name(action: String) -> String:
	var k := main_key(action)
	return OS.get_keycode_string(k) if k != KEY_NONE else "—"

## the action's main pad button, or -1
func main_button(action: String) -> int:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			return e.button_index
	return -1

const BTN_XBOX := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}
const BTN_SONY := {0: "✕", 1: "○", 2: "□", 3: "△", 4: "Share", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}

## Pad binding name for the connected pad (Xbox names when none is connected).
func button_name(action: String) -> String:
	var sony := pad_kind() == "sony"
	var b := main_button(action)
	if b >= 0:
		return (BTN_SONY if sony else BTN_XBOX).get(b, "Button %d" % b)
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_LEFT:
			return "L2" if sony else "LT"
	return "—"

func binding_name(action: String) -> String:
	return button_name(action) if not Input.get_connected_joypads().is_empty() else key_name(action)

## make `button` the action's main pad button; any other action that used it loses it
func rebind_button(action: String, button: int, save := true) -> void:
	for a in REBINDABLE:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton and e.button_index == button:
				InputMap.action_erase_event(a, e)
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			InputMap.action_erase_event(action, e)
			break
	var ne := InputEventJoypadButton.new()
	ne.button_index = button
	InputMap.action_add_event(action, ne)
	if save:
		_save_keys()
	keys_changed.emit()

## make `key` the action's main key; any other action that used it loses it
func rebind(action: String, key: int, save := true) -> void:
	for a in REBINDABLE:
		for e in InputMap.action_get_events(a):
			if e is InputEventKey and e.physical_keycode == key:
				InputMap.action_erase_event(a, e)
	var evs := InputMap.action_get_events(action)
	var first: InputEventKey = null
	for e in evs:
		if e is InputEventKey:
			first = e
			break
	var ne := InputEventKey.new()
	ne.physical_keycode = key
	if first:
		InputMap.action_erase_event(action, first)
	# put the new key first so it's the one shown in hints
	var rest := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ne)
	for e in rest:
		InputMap.action_add_event(action, e)
	if save:
		_save_keys()
	keys_changed.emit()

## back to the standard keys (every key of every rebindable action)
func reset_keys() -> void:
	for a in REBINDABLE:
		InputMap.erase_action(a)
	_setup()   # adds back only the actions that are missing, with their standard keys and buttons
	_save_keys()
	keys_changed.emit()

func _cfg_path() -> String:
	var sv := get_node_or_null("/root/Save")
	return sv.SET_PATH if sv else "user://settings.cfg"

func _save_keys() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_cfg_path())
	for sec in ["keys", "pad"]:
		if cfg.has_section(sec):
			cfg.erase_section(sec)
	for a in REBINDABLE:
		if main_key(a) != _defaults.get(a, KEY_NONE):
			cfg.set_value("keys", a, main_key(a))
		if main_button(a) != _pad_defaults.get(a, -1):
			cfg.set_value("pad", a, main_button(a))
	cfg.save(_cfg_path())

func _load_keys() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_cfg_path()) != OK:
		return
	if cfg.has_section("keys"):
		for a in cfg.get_section_keys("keys"):
			if a in REBINDABLE:
				rebind(a, int(cfg.get_value("keys", a)), false)
		# Old profiles may already use both keys assigned to a new action.
		for action in ["weapon_alt", "skill_alt"]:
			if not cfg.has_section_key("keys", action) and main_key(action) == KEY_NONE:
				for key in [KEY_M, KEY_O, KEY_Y, KEY_8, KEY_9]:
					var in_use := REBINDABLE.any(func(other):
						return InputMap.action_get_events(other).any(func(event): return event is InputEventKey and event.physical_keycode == key))
					if not in_use:
						rebind(action, key, false)
						break

func _pad_ui(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and e.button_index == button:
			return
	var ne := InputEventJoypadButton.new()
	ne.button_index = button
	InputMap.action_add_event(action, ne)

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
