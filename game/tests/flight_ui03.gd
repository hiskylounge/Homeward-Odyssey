extends SceneTree

var lab
var errors=0

func _init():
	run.call_deferred()

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	lab._input(e)

func check(ok,label):
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func capture(id):
	if DisplayServer.get_name()=="headless": return
	lab.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.save_png(OS.get_environment("FLIGHT_SHOTS")+"/FLAPPY03_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="":
		quit(2)
		return
	lab=load("res://modes/flappy/flight.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	for i in 3: key(KEY_UP)
	check(lab.stage.id=="FLAPPY-06","default")
	await capture("menu")
	for n in [6,7,8]:
		key(KEY_V)
		for i in 12:
			await process_frame
			if lab.mode!="search": break
		check(lab.mode=="map","map")
		await capture("map"+str(n))
		check(lab.routes.size()==3,"branches")
		key(KEY_TAB)
		check(lab.playback_data.branch==1,"lower route")
		key(KEY_G)
		key(KEY_RIGHT)
		await capture("zoom"+str(n))
		key(KEY_G)
		key(KEY_R)
		check(lab.loop_from>0 and lab.mode=="play","repeat")
		for i in 91: lab._physics_process(1.0/60)
		await capture("play"+str(n))
		key(KEY_F3)
		key(KEY_F3)
		await capture("debug"+str(n))
		lab.debug_mode=0
		for i in 300: lab._physics_process(1.0/60)
		check(lab.mode=="play" and lab.tick<lab.loop_to,"loop")
		key(KEY_ESCAPE)
		key(KEY_ESCAPE)
		key(KEY_ENTER)
		for i in 540:
			if lab.tick==165: key(KEY_SPACE)
			if lab.mode!="play": break
			lab.step()
		check(lab.mode=="freeze","impact")
		print(n," failure ",lab.m.outcome," ",lab.m.t," ",lab.m.hit_ids)
		for i in 43: lab._physics_process(1.0/60)
		await capture("result"+str(n))
		key(KEY_ESCAPE)
		key(KEY_DOWN)
	print("ROUTE SESSION FAILURES ",errors)
	quit(errors)
