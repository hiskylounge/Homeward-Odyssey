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
	if path: root.get_texture().get_image().save_png(path+"/Weather2_"+label+".png")
func check(ok):
	if not ok:
		errors+=1
		print(get_stack(),app.mode,app.menu)
func run():
	app=load("res://modes/run/comparison/main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	app.pattern=1004
	await snap("menu")
	var click=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=app.view.card(0).get_center()
	app._input(click)
	check(not app.menu and app.mode==1)
	key(KEY_F1)
	var same=app.view.sim.skyfall.waves
	var seed_id=app.pattern
	key(KEY_TAB)
	check(app.mode==2 and app.entry==0 and app.pattern==seed_id and app.view.sim.skyfall.waves!=same)
	key(KEY_P)
	for i in 140: app._physics_process(0)
	check(app.view.sim.now==0)
	key(KEY_P)
	for i in 660:
		app._physics_process(0)
		if app.view.sim.skyfall.active.size()==2: break
	check(app.view.sim.skyfall.pin_cursor==1)
	await snap("play")
	for i in 1800:
		if app.menu: break
		app._physics_process(0)
	check(app.menu and app.view.sim.fail=="METEOR")
	key(KEY_R)
	check(app.mode==2 and app.pattern==seed_id)
	key(KEY_TAB)
	for i in 800: app._physics_process(0)
	check(not app.menu and app.view.sim.skyfall.pin_cursor==0)
	key(KEY_N)
	check(app.mode==1 and app.pattern!=seed_id)
	key(KEY_2)
	check(app.entry==-1 and app.mode==2)
	print("UI errors ",errors)
	quit(errors)
