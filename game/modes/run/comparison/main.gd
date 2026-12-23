extends Node2D
const Route=preload("res://modes/run/comparison/route.gd")
var font=SystemFont.new()
var view=preload("res://modes/run/comparison/view.gd").new()
var menu=true
var mode=1
var records=["","","","","",""]
var pattern=0
var pending=0
var result=""
var paused=false
const DEFAULTS=[8,520,635]
var tuning=DEFAULTS.duplicate()
var edited=-1
var field=LineEdit.new()
var tags=["",""]

func cell(i):
	return Rect2(365+576*i,174,138,58)

func reset_rect():
	return Rect2(1632,47,180,58)

func set_value(i,value):
	tuning[i]=clampi(value,0 if i==0 else Route.MIN_RATE,Route.MAX_COUNT if i==0 else Route.MAX_RATE)
	if tuning[1]>tuning[2]: tuning[3-i]=tuning[i]
	view.queue_redraw()

func edit(i):
	edited=i
	field.position=cell(i).position
	field.size=cell(i).size
	field.text=str(tuning[i])
	field.show()
	field.grab_focus()
	field.select_all()

func commit(cancel:=false):
	if edited<0: return
	var i=edited
	edited=-1
	var value=field.text.strip_edges()
	field.hide()
	if not cancel and value.is_valid_int() and value.length()<=9: set_value(i,int(value))
	view.queue_redraw()

func adjust(pos):
	commit()
	if reset_rect().has_point(pos):
		tuning=DEFAULTS.duplicate()
		view.queue_redraw()
		return true
	for i in 3:
		var rect=cell(i)
		if rect.has_point(pos):
			edit(i)
			return true
		for sign_dir in [-1,1]:
			if Rect2(rect.position+Vector2(-66 if sign_dir<0 else 146,0),Vector2(58,58)).has_point(pos):
				set_value(i,tuning[i]+sign_dir*(1 if i==0 else 5))
				return true
	return false


func _ready():
	font.font_names=["Malgun Gothic","Arial"]
	DisplayServer.window_set_title("ODYSSEY   /   RUN   ·   D-1 ~ D-6")
	add_child(view)
	add_child(field)
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",27)
	field.hide()
	view.sim=Route.create(1)
	view.refresh()
	view.runner.hide()

func launch(number:int,repeat_pattern:=false):
	mode=number
	pending=0
	menu=false
	paused=false
	result=""
	if mode>=5 and not repeat_pattern:
		pattern=1000+posmod(pattern-1000+randi_range(1,8999),9000)
	view.sim=Route.create(mode,pattern,tuning[0],tuning[1],tuning[2])
	if mode>=5: pattern=view.sim.pattern
	view.terrain_start=-INF
	view.seen_events=0
	view.fx.clear()
	view.refresh()

func home():
	menu=true
	view.runner.hide()
	view.queue_redraw()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not menu and is_inside_tree():
		paused=true
		pending=0
		view.queue_redraw()

func _input(e):
	if edited>=0 and e is InputEventKey:
		if e.pressed and e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_TAB]:
			var i=edited
			commit(e.keycode==KEY_ESCAPE)
			if e.keycode==KEY_TAB: edit((i+1)%3)
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion and menu:
		view.queue_redraw()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and menu:
		if edited>=0 and cell(edited).has_point(e.position): return
		if adjust(e.position):
			get_viewport().set_input_as_handled()
			return
		for i in 6:
			if view.card(i).has_point(e.position):
				launch(i+1,true)
				return
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.keycode:
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: launch(e.keycode-KEY_0,true)
		KEY_R,KEY_ENTER: launch(mode,true)
		KEY_N: if mode>=5: launch(mode)
		KEY_ESCAPE:
			if menu: get_tree().quit()
			else: home()
		KEY_P:
			if not menu:
				paused=not paused
				pending=0
				view.queue_redraw()
		KEY_SPACE:
			if not menu and not paused and view.sim.clock.elapsed>=0: pending+=1

func _physics_process(_dt):
	if menu or paused: return
	var m=view.sim
	var left=Input.is_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
	var right=Input.is_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
	m.steer(int(right)-int(left))
	while pending>0:
		m.press()
		pending-=1
	m.step()
	if m.clock.result:
		var why={"":"완주","OBSTACLE":"암석 충돌","CLIFF_FALL":"추락","METEOR":"별똥별 피격","COLLAPSE":"붕괴에 휩쓸림"}
		result=why.get(m.fail,m.fail)
		records[mode-1]="%s    %.1f초    %d%%"%[result,m.now,floori(100*m.x/m.finish_x)]
		if mode>=5:
			tags[mode-5]="#%04d · %d개"%[pattern,tuning[0]]
			if mode==6: tags[1]+=" · %d~%d"%[tuning[1],tuning[2]]
		home()
	else: view.refresh()
