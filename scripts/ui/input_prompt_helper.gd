class_name InputPromptHelper
extends RefCounted

# Reads live key/button bindings from InputMap so HUD hints, interact keycaps,
# and Field Manual text update automatically when players rebind controls.


static func key_label(action_name: StringName, fallback: String = "") -> String:
	if not InputMap.has_action(action_name):
		return fallback
	if GameSettings.touch:
		return TouchControls.label_of(action_name)
	var evs: Array[InputEvent] = InputMap.action_get_events(action_name)
	if evs.is_empty():
		return fallback if fallback != "" else "Unbound"
	var ev: InputEvent = evs[0]
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code: Key = k.physical_keycode if k.physical_keycode != 0 else k.keycode
		match code:
			KEY_ESCAPE: return "Esc"
			KEY_TAB: return "Tab"
			KEY_SPACE: return "Space"
			KEY_SHIFT: return "Shift"
			KEY_CTRL: return "Ctrl"
			KEY_ALT: return "Alt"
			KEY_ENTER, KEY_KP_ENTER: return "Enter"
			_:
				var txt: String = OS.get_keycode_string(code)
				return txt if txt != "" else (fallback if fallback != "" else "Key %d" % int(code))
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel Down"
			_: return "Mouse %d" % int((ev as InputEventMouseButton).button_index)
	if ev is InputEventJoypadButton:
		return "Pad %d" % int((ev as InputEventJoypadButton).button_index)
	return fallback if fallback != "" else "Bound"


static func bracket(action_name: StringName, fallback: String = "") -> String:
	return "[%s]" % key_label(action_name, fallback)


static func format_tokens(text: String) -> String:
	var out: String = text
	var open_idx: int = out.find("{")
	while open_idx != -1:
		var close_idx: int = out.find("}", open_idx + 1)
		if close_idx == -1:
			break
		var token: String = out.substr(open_idx + 1, close_idx - open_idx - 1)
		if token != "" and InputMap.has_action(StringName(token)):
			var rep: String = key_label(StringName(token), token)
			out = out.substr(0, open_idx) + rep + out.substr(close_idx + 1)
			open_idx = out.find("{", open_idx + rep.length())
		else:
			open_idx = out.find("{", close_idx + 1)
	return out
