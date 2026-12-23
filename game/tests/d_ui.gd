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
	key(KEY_5)
	var layout=app.view.sim.skyfall.drops.duplicate(true)
	key(KEY_6)
	check(app.view.sim.skyfall.drops==layout and app.view.sim.chase)
	key(KEY_R)
	check(app.view.sim.skyfall.drops==layout)
	key(KEY_N)
	check(app.view.sim.skyfall.drops!=layout)
	var m=app.view.sim
	for i in 650:
		m.steer(1)
		if m.x>=2265 and m.counts[0]==0: m.press()
		m.step()
		if m.skyfall.pin_cursor==1:
			for j in 30: m.step()
			break
	check(not m.fail and m.skyfall.active.size()==1)
	app.view.refresh()
	await snap("random")
	key(KEY_4)
	for i in 300: app._physics_process(0)
	check(app.menu and app.view.sim.fail=="COLLAPSE")
	click.position=app.cell(0).get_center()
	root.push_input(click.duplicate(),true)
	Input.flush_buffered_events()
	await process_frame
	check(app.edited==0 and app.field.has_selection())
	for code in [KEY_1,KEY_6,KEY_ENTER]:
		var k=InputEventKey.new()
		k.keycode=code
		k.unicode=code
		k.pressed=true
		Input.parse_input_event(k)
		Input.flush_buffered_events()
	check(app.menu and app.tuning[0]==16)
	click.position=app.cell(1).position+Vector2(160,25)
	app._input(click)
	check(app.tuning[1]==525)
	app.edit(2)
	app.field.text="525"
	key(KEY_ENTER)
	key(KEY_6)
	var run=app.view.sim
	check(run.skyfall.drops.size()==16 and run.slow_rate==525 and run.fast_rate==525)
	for i in 320: app._physics_process(0)
	check(app.menu and run.fail=="COLLAPSE" and abs(run.now-780.0/525)<.01)
	await snap("tuned")
	click.position=app.reset_rect().get_center()
	app._input(click)
	check(app.tuning==[8,520,635])
	print("UI errors ",errors)
	quit(errors)
