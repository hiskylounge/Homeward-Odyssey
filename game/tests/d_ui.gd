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
	if path: root.get_texture().get_image().save_png(path+"/Terrain_"+label+".png")
func check(ok):
	if not ok:
		errors+=1
		print(get_stack(),app.mode,app.menu)
func run():
	app=load("res://modes/run/comparison/main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	await snap("menu")
	var click=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=app.view.card(1).get_center()
	app._input(click)
	check(app.mode==2 and not app.menu)
	key(KEY_TAB)
	check(app.mode==3)
	key(KEY_F3)
	check(app.view.sim.x==5740)
	key(KEY_P)
	check(app.paused)
	key(KEY_R)
	check(not app.paused and app.entry==2)
	var m=app.view.sim
	for j in 92:
		m.steer(1)
		if m.x>=6070 and m.counts[0]==0: m.press()
		m.step()
	app.view.refresh()
	await snap("jump")
	key(KEY_1)
	check(app.mode==1 and app.entry==0)
	key(KEY_ESCAPE)
	check(app.menu)
	print("UI errors ",errors)
	quit(errors)
