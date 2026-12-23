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
var entry=0
func _ready():
	font.font_names=["Malgun Gothic","Arial"]
	DisplayServer.window_set_title("ODYSSEY   /   RUN   ·   TERRAIN   /   지형 비교")
	add_child(view)
	view.sim=Route.create(mode)
	view.refresh()
	view.runner.hide()

func launch(number:int,section:=0):
	mode=number
	entry=section
	pending=0
	menu=false
	paused=false
	result=""
	view.sim=Route.create(mode,entry)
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
	if menu and e is InputEventMouseMotion: view.queue_redraw()
	if menu and e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		for i in 3:
			if view.card(i).has_point(e.position):
				launch(i+1)
				return
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.keycode:
		KEY_1,KEY_2,KEY_3: launch(e.keycode-KEY_0)
		KEY_F1,KEY_F2,KEY_F3: launch(mode,e.keycode-KEY_F1)
		KEY_TAB: launch(mode%3+1)
		KEY_R,KEY_ENTER: launch(mode,entry)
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
		var status="완주" if not m.fail else "추락"
		var msg="%s   ·   %.1f초   ·   점프 %d회   ·   2단 %d회"%[status,m.now,m.counts[0],m.counts[1]]
		result="%s    /    %s    /    %s"%[Route.NAMES[mode-1],"처음부터" if not entry else "F%d 연습"%(entry+1),msg]
		if not entry: records[mode-1]=msg
		home()
	else: view.refresh()
