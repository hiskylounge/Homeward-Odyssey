extends RefCounted
# Godot uses physical button positions. Switch A is east, B is south.
static func nintendo(device: int) -> bool:
	var name := Input.get_joy_name(device).to_lower()
	return "nintendo" in name or "switch" in name or "joy-con" in name or Input.get_joy_info(device).get("vendor_id",0) == 0x057e

static func command(e: InputEvent, playing: bool) -> String:
	if not e.is_pressed() or e.is_echo():
		return ""
	if e is InputEventKey:
		match e.keycode:
			KEY_SPACE: return "action" if playing else ""
			KEY_ENTER, KEY_KP_ENTER: return "" if playing else "ok"
			KEY_ESCAPE: return "pause" if playing else "back"
			KEY_F11: return "screen"
	if e is InputEventJoypadButton:
		return pad_command(e.button_index,nintendo(e.device),playing)
	return ""

static func pad_command(button:int, east:bool, playing:bool) -> String:
	if button == JOY_BUTTON_START:
		return "pause"
	if button == (JOY_BUTTON_B if east else JOY_BUTTON_A):
		return "action" if playing else "ok"
	if button == (JOY_BUTTON_A if east else JOY_BUTTON_B):
		return "back"
	return ""
