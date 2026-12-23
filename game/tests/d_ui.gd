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
	if path: root.get_texture().get_image().save_png(path+"/RunD_"+label+".png")
func check(ok):
	if not ok:
		errors+=1
		print(get_stack(),app.edited,app.tuning,app.mode,app.menu,app.field.text)
func run():
	app=load("res://modes/run/comparison/main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	await snap("menu")
	var click=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=app.view.card(0).get_center()
	app._input(click)
	check(not app.menu and app.mode==1)
	key(KEY_2)
	var same=app.view.sim.skyfall.waves
	key(KEY_3)
	check(app.view.sim.skyfall.waves==same and app.view.sim.chase)
	key(KEY_F5)
	check(app.entry==4 and app.mode==3)
	key(KEY_P)
	check(app.paused)
	key(KEY_P)
	for i in 350:
		var m=app.view.sim
		m.steer(1)
		if m.x>=23465 and m.counts[0]==0: m.press()
		m.step()
		if m.skyfall.active.size()==3:
			for j in 16: m.step()
			break
	check(app.view.sim.skyfall.active.size()==3)
	app.view.refresh()
	await snap("cross")
	key(KEY_R)
	check(app.entry==4 and app.view.sim.skyfall.waves==same)
	key(KEY_N)
	check(app.view.sim.skyfall.waves!=same)
	for i in 350: app._physics_process(0)
	check(app.menu and app.view.sim.fail=="COLLAPSE")
	await snap("finish")
	print("UI errors ",errors)
	quit(errors)
