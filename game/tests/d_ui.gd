extends SceneTree
var app
var errors=0
func _initialize(): run.call_deferred()
func key(code):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	app._input(e)
func snap(label):
	await process_frame
	await RenderingServer.frame_post_draw
	var path=OS.get_environment("FLIGHT_SHOTS")
	if path: root.get_texture().get_image().save_png(path+"/Crust_"+label+".png")
func check(ok):
	if not ok:
		errors+=1
		print(get_stack(),app.mode,app.menu)
func run():
	app=load("res://modes/run/comparison/main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	app.pattern=1004
	app.env_panel.values=app.Route.DEFAULT_AIR.duplicate()
	await snap("menu")
	key(KEY_F3)
	key(KEY_C)
	check(app.view.sim.patches.is_empty() and app.entry==2)
	key(KEY_C)
	check(app.view.sim.patches[0].a==230)
	key(KEY_C)
	key(KEY_EQUAL)
	check(is_equal_approx(app.view.sim.delay,.90))
	key(KEY_MINUS)
	for i in 225:
		app.view.sim.steer(1)
		app.view.sim.step()
	app.view.refresh()
	await snap("crack")
	check(app.view.sim.patches[6].at>0)
	key(KEY_F4)
	check(app.mode==2 and app.view.sim.x==14700)
	key(KEY_TAB)
	check(app.mode==3 and app.entry==3 and app.view.sim.course.gravity()==1800)
	key(KEY_TAB)
	check(app.mode==1 and app.view.sim.course.gravity()==900)
	var m=app.view.sim
	for j in 173:
		m.steer(1)
		if m.x>=15450 and m.counts[0]==0: m.press()
		m.step()
	app.view.refresh()
	await snap("jump")
	key(KEY_M)
	check(app.mode==1 and app.weather==2 and app.view.sim.skyfall!=null)
	key(KEY_F8)
	app.panel.apply_settings()
	check(app.mode==1 and app.weather==3 and app.entry==3)
	key(KEY_M)
	check(app.view.sim.skyfall==null)
	key(KEY_2)
	check(app.view.sim.course.gravity()==1500 and app.entry==-1)
	key(KEY_F9)
	check(app.env_panel.visible)
	await snap("settings")
	var p=app.env_panel
	p.fields[0].value=.4
	p.fields[4].value=1.8
	p.choose(1)
	p.apply_settings()
	check(app.view.sim.wind_sign()==1)
	key(KEY_W)
	check(app.view.sim.wind_sign()==-1)
	key(KEY_TAB)
	check(is_equal_approx(app.view.sim.course.gravity(),2700))
	key(KEY_TAB)
	check(is_equal_approx(app.view.sim.course.gravity(),600))
	for i in 140:
		app.view.sim.step()
	app.view.refresh()
	await snap("wind")
	key(KEY_W)
	check(app.view.sim.settings[6]==3)
	var cfg=ConfigFile.new()
	check(cfg.load(p.PATH)==OK and cfg.get_value("air","values")==p.values)
	key(KEY_F9)
	p.fill(app.Route.DEFAULT_AIR)
	p.apply_settings()
	print("UI errors ",errors)
	quit(errors)
