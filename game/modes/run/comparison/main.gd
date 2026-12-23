extends Node2D
const Route=preload("res://modes/run/comparison/route.gd")
var font=SystemFont.new()
var view=preload("res://modes/run/comparison/view.gd").new()
var menu=true
var mode=1
var records=["","",""]
var pending=0
var result=""
var paused=false

func _ready():
	font.font_names=["Malgun Gothic","Arial"]
	DisplayServer.window_set_title("ODYSSEY   /   RUN   ·   D-1   D-2   D-3")
	add_child(view)
	view.sim=Route.create(1)
	view.refresh()
	view.runner.hide()

func launch(number:int):
	mode=number
	pending=0
	menu=false
	paused=false
	result=""
	view.sim=Route.create(mode)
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
	if e is InputEventMouseMotion and menu:
		view.queue_redraw()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and menu:
		for i in 3:
			if view.card(i).has_point(e.position):
				launch(i+1)
				return
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.keycode:
		KEY_1,KEY_2,KEY_3: launch(e.keycode-KEY_0)
		KEY_R,KEY_ENTER: launch(mode)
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
		home()
	else: view.refresh()
