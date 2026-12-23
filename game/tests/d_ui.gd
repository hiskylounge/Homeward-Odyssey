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
	if not ok: errors+=1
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
	check(app.mode==2 and app.view.sim.skyfall!=null)
	key(KEY_3)
	key(KEY_P)
	check(app.paused)
	key(KEY_P)
	for i in 283: app._physics_process(0)
	await snap("chase")
	for i in 90: app._physics_process(0)
	check(app.menu and app.view.sim.fail=="COLLAPSE")
	await snap("finish")
	key(KEY_R)
	check(not app.menu and app.mode==3)
	key(KEY_ESCAPE)
	check(app.menu)
	key(KEY_1)
	check(app.mode==1 and app.view.sim.skyfall==null)
	print("UI errors ",errors)
	quit(errors)
