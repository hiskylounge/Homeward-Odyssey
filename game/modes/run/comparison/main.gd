extends Node2D
const Route=preload("res://modes/run/comparison/route.gd")
var font=SystemFont.new()
var view=preload("res://modes/run/comparison/view.gd").new()
var menu=true
var mode=2
var records=["","",""]
var pattern=Route.SEEDS.pick_random()
var pending=0
var result=""
var paused=false
var entry=-1
const QUICK=[1001,1008,1002,1006,1011]
var quick_index=-1
var quick=false

func _ready():
	font.font_names=["Malgun Gothic","Arial"]
	DisplayServer.window_set_title("ODYSSEY   /   RUN   ·   ORBIT   /   궤적 읽기")
	add_child(view)
	view.sim=Route.create(mode,pattern)
	view.refresh()
	view.runner.hide()

func launch(number:int,from_wave:=-1,short_run:=false):
	quick=short_run
	mode=number
	entry=from_wave
	pending=0
	menu=false
	paused=false
	result=""
	view.sim=Route.create(mode,pattern,entry)
	if quick: view.sim.finish_x=25200.0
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
		for i in 7:
			if view.slot(i).has_point(e.position):
				launch(mode,i)
				return
		for i in 3:
			if view.card(i).has_point(e.position):
				launch(i+1)
				return
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode>=KEY_F1 and e.keycode<=KEY_F7:
		launch(mode,e.keycode-KEY_F1)
		return
	match e.keycode:
		KEY_1,KEY_2,KEY_3: launch(e.keycode-KEY_0)
		KEY_TAB:
			quick_index=(quick_index+1)%QUICK.size()
			pattern=QUICK[quick_index]
			launch(2,4,true)
		KEY_R,KEY_ENTER: launch(mode,entry,quick)
		KEY_N:
			if mode==1: mode=2
			var old=pattern
			while pattern==old: pattern=Route.SEEDS.pick_random()
			launch(mode,entry,quick)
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
		if quick and not m.fail: result="통과"
		if entry<0:
			records[mode-1]="#%d    %s    %.1f초    %d%%"%[pattern,result,m.now,floori(100*m.x/m.finish_x)]
		home()
	else: view.refresh()
