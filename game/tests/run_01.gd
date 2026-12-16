extends SceneTree
const Sim = preload("res://modes/run/simulation.gd")
const DATA = preload("res://data/run_01.tres")
var checks := 0
var failures := 0

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(description)

func _initialize():
	call_deferred("run")

func key(view,code,echo:=false):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	view._input(event)
	event.pressed = false
	view._input(event)

func capture(name:String):
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png("user://"+name+".png")==OK,"save screenshot")

func run():
	for hz in [60,120]:
		Engine.physics_ticks_per_second=hz
		for fast in [false,true]:
			var m := Sim.new(DATA,fast)
			var speed := 960 if fast else 600
			check(m.speed==speed and m.is_fast==fast and m.zoom_out==1.4,"shared view")
			for i in hz*3-1: m.step()
			check(not m.press() and m.x==0,"no buffering")
			m.step()
			check(m.events.size()==1 and m.events[0].event=="countdown_ignored","no phantom landing")
			check(m.clock.elapsed==0 and m.jumps==0 and m.press(),"new press at start")
			for i in roundi(hz*.6): m.step()
			check(m.y==270 and m.vy==0 and m.x==speed*.6,"apex")
			check(m.press() and not m.press(),"double only once")
			for i in roundi(hz*.6): m.step()
			check(m.y==540 and m.vy==0,"double apex")
			for i in hz: m.step()
			check(m.jumps==0 and m.y==0 and m.vy==0,"land")
			for i in hz*6-m.tick: m.step()
			check(m.clock.elapsed==m.clock.safety and m.clock.progress()==.05,"safety")
			m.press()
			for i in roundi(hz*1.2): m.step()
			check(m.jumps==0 and m.press() and m.jumps==1,"immediate jump on landing")
			for i in hz*60: m.step()
			check(m.clock.result=={"stage_id":m.clock.stage_id,"success":true,"progress":1.0},"result")
			check(m.x==speed*60 and not m.press() and m.history.size()==5*hz,"stopped")
	var limited = DATA.duplicate()
	limited.fall_ratio = 1.0
	var sim := Sim.new(limited,false)
	for i in 360: sim.step()
	sim.press()
	for i in 72: sim.step()
	sim.press()
	for i in 144: sim.step()
	check(sim.vy==-900 and sim.y==270,"terminal clamp")
	Engine.physics_ticks_per_second=60
	var view=load("res://main.tscn").instantiate()
	root.add_child(view)
	view.set_physics_process(false)
	var lab=view.run_lab
	key(view,KEY_ENTER)
	key(view,KEY_DOWN)
	key(view,KEY_ENTER)
	check(view.page=="run_setup","menu")
	var render := DisplayServer.get_name()!="headless"
	if render:
		view.settings.show_fps=false
		await capture("setup")
	key(view,KEY_ENTER)
	check(view.page=="run" and lab.sim.speed==600,"launch normal")
	key(view,KEY_SPACE)
	for i in 180: lab.tick(1./60)
	key(view,KEY_SPACE,true)
	check(lab.sim.jumps==0,"held ignored")
	for i in 197: lab.tick(1./60)
	if render: await capture("ground")
	key(view,KEY_SPACE)
	for i in 36: lab.tick(1./60)
	key(view,KEY_F3)
	check(lab.inspect and lab.sim.y==270,"inspector")
	var normal_pos:Vector2 = lab.runner.position
	var normal_scale:Vector2 = lab.runner.scale
	check(normal_scale.is_equal_approx(Vector2.ONE/1.4),"normal framing")
	check(is_equal_approx(lab.runner.phase,lab.sim.clock.elapsed/1e6*12*TAU/8),"normal cadence")
	if render: await capture("air")
	key(view,KEY_ESCAPE)
	var snap = lab.sim.sample()
	for i in 30: lab.tick(1./60)
	check(lab.sim.clock.paused and lab.sim.sample()==snap,"pause freeze")
	key(view,KEY_ESCAPE)
	key(view,KEY_SPACE)
	check(lab.sim.jumps==2,"resume and jump")
	for i in 21: lab.tick(1./60)
	if render:
		await capture("double")
		key(view,KEY_F5)
		check("PNG" in lab.message,"save bundle")
	key(view,KEY_ESCAPE)
	key(view,KEY_DOWN)
	key(view,KEY_ENTER)
	check(view.page=="run_setup" and not lab.visible,"abort")
	key(view,KEY_UP)
	key(view,KEY_RIGHT)
	key(view,KEY_DOWN)
	key(view,KEY_ENTER)
	check(lab.sim.speed==960 and lab.sim.tick==0,"fresh fast")
	for i in 180: lab.tick(1./60)
	key(view,KEY_SPACE)
	for i in 36: lab.tick(1./60)
	check(lab.runner.position.is_equal_approx(normal_pos) and lab.runner.scale==normal_scale,"same framing at apex")
	check(is_equal_approx(lab.runner.phase,lab.sim.clock.elapsed/1e6*15*TAU/8),"fast cadence")
	for i in 3584: lab.tick(1./60)
	check(lab.sim.clock.result.success and lab.sim.x==57600,"complete")
	if render: await capture("done")
	key(view,KEY_ENTER)
	check(lab.sim.tick==0 and lab.sim.counts==[0,0],"independent new session")
	print("RUN CHECKS=",checks," FAILED=",failures)
	quit(1 if failures else 0)
