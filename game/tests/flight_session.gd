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
	im.save_png(OS.get_environment("FLIGHT_SHOTS")+"/FLAPPY01_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="":
		quit(2)
		return
	lab=load("res://modes/flappy/flight.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	for i in 8: key(KEY_UP)
	await capture("menu")
	key(KEY_F2)
	key(KEY_D)
	key(KEY_RIGHT)
	check(lab.tuning.values.normal==4.1,"adjust")
	key(KEY_D)
	key(KEY_ENTER)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	key(KEY_SPACE)
	for i in 180: lab.step()
	check(lab.tick==0 and lab.m.t==0 and lab.pending==0,"countdown")
	key(KEY_SPACE)
	for i in 12: lab.step()
	check(lab.m.vy<0 and lab.m.vx==640,"launch")
	key(KEY_ESCAPE)
	lab._physics_process(1.0/60)
	check(lab.tick==12,"pause")
	key(KEY_ENTER)
	lab.debug_mode=3
	await capture("preview")
	while lab.mode=="play": lab.step()
	var end=lab.m.t
	check(lab.mode=="freeze" and lab.m.outcome=="bottom","failure")
	for i in 42: lab._physics_process(1.0/60)
	check(lab.mode=="result","result timing")
	await capture("result")
	key(KEY_F4)
	while lab.mode=="play": lab.step()
	check(lab.m.t==end,"replay")
	for i in 43: lab._physics_process(1.0/60)
	key(KEY_F6)
	key(KEY_LEFT)
	check(lab.mode=="frame" and lab.m.t<end,"previous")
	key(KEY_F8)
	check(lab.mode=="map" and lab.m.t==end,"map")
	key(KEY_ESCAPE)
	key(KEY_F9)
	check(lab.mode=="stats","stats")
	await capture("stats")
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	for i in 3780:
		if lab.tick>=0 and lab.tick%57==0: key(KEY_SPACE)
		lab.step()
	check(lab.m.outcome=="success","success")
	for i in 30: lab._physics_process(1.0/60)
	check(lab.mode=="result","success timing")
	await capture("success")
	key(KEY_F7)
	check(abs(lab.m.t-55.0)<0.0001,"last 5 seconds")
	print("SESSION FAILURES ",errors)
	quit(errors)
