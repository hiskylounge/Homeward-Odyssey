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
	if path: root.get_texture().get_image().save_png(path+"/Lava_"+label+".png")
func check(ok):
	if not ok:
		errors+=1
		print(get_stack(),app.mode,app.menu)
func run():
	app=load("res://modes/run/comparison/main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	app.pattern=1004
	app.env_panel.values=app.Route.PRESET.duplicate()
	await snap("menu")
	key(KEY_F3)
	key(KEY_EQUAL)
	check(app.view.sim.lava_speed==110)
	key(KEY_MINUS)
	key(KEY_U)
	check(app.view.sim.lava_cap==80)
	key(KEY_O)
	for kind in [2,3,1]:
		var m=app.view.sim
		for i in 258:
			m.steer(1)
			if i==157 or i==206: m.press()
			m.step()
		app.view.refresh()
		await snap(str(kind))
		check(not m.fail and app.mode==kind and app.entry==2)
		key(KEY_TAB)
	key(KEY_V)
	check(app.view.sim.bands.size()==6)
	key(KEY_1)
	key(KEY_F4)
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
	check(app.mode==3 and app.view.sim.settings[2]==1.8)
	key(KEY_TAB)
	check(app.mode==1 and app.view.sim.settings[0]==.4)
	for i in 140:
		app.view.sim.step()
	app.view.refresh()
	await snap("wind")
	key(KEY_W)
	check(app.view.sim.settings[6]==3)
	var cfg=ConfigFile.new()
	check(cfg.load(p.PATH)==OK and cfg.get_value("air","values")==p.values)
	key(KEY_F9)
	p.fill(app.Route.PRESET)
	p.apply_settings()
	print("UI errors ",errors)
	quit(errors)
