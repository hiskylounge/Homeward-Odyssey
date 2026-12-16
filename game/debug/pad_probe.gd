extends RefCounted

const Controls = preload("res://core/controls.gd")
const NAMES := ["확인 / 액션", "취소", "일시정지", "십자키 ↑", "십자키 ↓", "십자키 ←", "십자키 →", "스틱 ↑", "스틱 ↓", "스틱 ←", "스틱 →"]
const BUTTONS := [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]
var device := -1
var seen := {}
var last := "입력 대기"
var latched := Vector2.ZERO

func reset(id:int):
	device=id
	seen.clear()
	latched=Vector2.ZERO
	last="입력 대기"

func receive(e:InputEvent, east:bool) -> int:
	var slot := -1
	if e is InputEventJoypadButton and e.pressed:
		var command := Controls.pad_command(e.button_index,east,false)
		slot=["ok","back","pause"].find(command)
		if e.button_index in BUTTONS:
			slot=3+BUTTONS.find(e.button_index)
		last="버튼 %d" % e.button_index
	elif e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var axis:int=e.axis
		if absf(e.axis_value)<0.33:
			latched[axis]=0
		if absf(e.axis_value)<0.65 or latched[axis]!=0:
			return -1
		latched[axis]=signf(e.axis_value)
		slot=(9 if axis==0 else 7)+(1 if e.axis_value>0 else 0)
		last="축 %d  %.2f" % [axis,e.axis_value]
	if slot>=0:
		last+="   →   "+NAMES[slot]
		seen[slot]=true
	return slot
