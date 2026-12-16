extends SceneTree
# Run with Godot --headless --script res://tests/foundation.gd
const Clock = preload("res://modes/common/action_clock.gd")
const Rules = preload("res://data/common.tres")
const Settings = preload("res://core/settings.gd")
var checks := 0
var failures := 0

func check(ok:bool, what:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _initialize():
	call_deferred("run")

func run():
	var c := Clock.new("test",Rules)
	check(c.elapsed==-3000000 and c.progress()==0,"countdown")
	c.advance(3000000)
	check(c.elapsed==0,"start")
	c.advance(3000000)
	check(c.elapsed==c.safety and is_equal_approx(c.progress(),0.05),"safety counts")
	c.paused=true
	c.advance(60000000,3000000)
	check(c.elapsed==3000000 and c.result.is_empty(),"paused")
	c.paused=false
	c.advance(42000000,45000000,"test")
	check(c.result=={"stage_id":"test","success":false,"progress":0.75},"result fields")
	for offset in [-1000,-1,0,1,1000]:
		var sim := Clock.new("test",Rules)
		var calls := []
		sim.finished.connect(func(data): calls.append(data))
		sim.advance(62990000)
		sim.advance(16667,60000000+offset,"hit")
		sim.advance(16667,60000001,"second")
		check(calls.size()==1 and sim.result.success==(offset>=0),"order %d" % offset)
		check(sim.elapsed==60000000+mini(0,offset),"time %d" % offset)
	var config := Settings.new()
	config.path="user://foundation-test-%d.cfg" % OS.get_process_id()
	config.size_index=0
	config.show_fps=false
	check(config.apply(root)==OK,"save")
	config.size_index=3
	config.read_settings()
	check(config.size_index==0 and not config.show_fps,"load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(config.path))
	var view=load("res://main.tscn").instantiate()
	root.add_child(view)
	for i in 3:
		view.handle("ok")
	check(view.page=="play","open lab")
	view.handle("action")
	check(view.page=="play","early action blocked")
	for i in 360:
		view._physics_process(0)
	check(view.clock.elapsed==3000000,"tick rounding")
	view.handle("pause")
	view._physics_process(0)
	check(view.page=="pause" and view.clock.elapsed==3000000,"pause UI")
	view.handle("back")
	view.handle("action")
	check(view.page=="result" and not view.clock.result.success,"manual hit")
	for i in 3:
		view.scenario=i
		view.start()
		for tick in 3780:
			view._physics_process(0)
		check(view.page=="result" and view.clock.result.success==(i!=1),"scenario %d" % i)
	var pad := InputEventJoypadButton.new()
	pad.pressed=true
	pad.button_index=JOY_BUTTON_START
	check(view.Controls.command(pad,true)=="pause","pad start")
	var ev:=InputEventKey.new()
	ev.pressed=true
	ev.keycode=KEY_SPACE
	ev.echo=true
	check(view.Controls.command(ev,true)=="","held key")
	check(view.Controls.pad_command(JOY_BUTTON_B,true,true)=="action","Switch A action")
	check(view.Controls.pad_command(JOY_BUTTON_B,true,false)=="ok","Switch A confirm")
	check(view.Controls.pad_command(JOY_BUTTON_A,true,false)=="back","Switch B")
	check(view.Controls.pad_command(JOY_BUTTON_A,false,true)=="action","standard A")
	view.go("home")
	var d:=InputEventJoypadButton.new()
	d.button_index=JOY_BUTTON_DPAD_DOWN
	d.pressed=true
	view._input(d)
	check(view.index==1,"D-pad")
	var axis:=InputEventJoypadMotion.new()
	axis.axis=JOY_AXIS_LEFT_Y
	axis.axis_value=0.8
	view._input(axis)
	view._input(axis)
	check(view.index==2,"stick latch")
	view.open_probe()
	check(view.page=="probe","open controller diagnostics")
	for button in [JOY_BUTTON_B,JOY_BUTTON_A,JOY_BUTTON_START,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
		pad.button_index=button
		view.probe.receive(pad,true)
	for a in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		axis.axis=a
		for direction in [-1.0,1.0]:
			axis.axis_value=0
			view.probe.receive(axis,true)
			axis.axis_value=direction
			view.probe.receive(axis,true)
	check(view.probe.seen.size()==11,"all probe slots")
	view.probe.reset(-1)
	check(view.probe.seen.is_empty(),"reset diagnostics")
	ev.echo=false
	ev.keycode=KEY_ESCAPE
	view._input(ev)
	check(view.page=="home" and view.index==4,"exit diagnostics")
	print("CHECKS=",checks," FAILED=",failures)
	quit(1 if failures else 0)
