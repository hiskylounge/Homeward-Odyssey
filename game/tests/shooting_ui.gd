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

func check(ok,msg):
	if not ok:
		printerr("FAIL ",msg)
		errors+=1

func capture(id):
	if DisplayServer.get_name()=="headless": return
	lab.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/SHOOTING01_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="": quit(2); return
	lab=load("res://modes/shooting/shooting.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	for i in 3: key(KEY_UP)
	check(lab.shooting and lab.stage.id=="SHOOTING-01","launch")
	await capture("menu")
	key(KEY_F2)
	key(KEY_D)
	key(KEY_UP)
	key(KEY_RIGHT)
	check(is_equal_approx(lab.tuning.values.shot_speed,1.05),"tuning")
	key(KEY_D)
	await capture("settings")
	key(KEY_ENTER)
	key(KEY_DOWN)
	key(KEY_DOWN)
	check(lab.stage.id=="SHOOTING-03","stage")
	key(KEY_V)
	for i in 10:
		await process_frame
		if lab.mode!="search": break
	check(lab.routes.size()==2 and lab.mode=="map","verify")
	await capture("map")
	key(KEY_TAB)
	check(not lab.m.combat.enabled and lab.m.combat.destroyed.is_empty(),"dodge")
	key(KEY_TAB)
	key(KEY_RIGHT)
	await capture("zoom")
	key(KEY_ENTER)
	check(lab.m.combat.enabled,"attack")
	while lab.tick<177 and lab.mode=="play": lab.step()
	await capture("play")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	key(KEY_SPACE)
	for i in 180: lab.step()
	check(lab.m.combat.fired==0,"held")
	var path=lab.routes[1].inputs
	while lab.mode=="play":
		if lab.tick in path: key(KEY_SPACE)
		lab.step()
	check(lab.m.outcome=="success","live")
	var events=lab.m.combat.events.duplicate(true)
	for i in 31: lab._physics_process(1.0/60)
	await capture("result")
	key(KEY_F4)
	while lab.mode=="play": lab.step()
	check(lab.m.combat.events==events,"replay")
	for i in 31: lab._physics_process(1.0/60)
	key(KEY_F7)
	check(lab.tick==4200,"last five")
	key(KEY_ESCAPE)
	key(KEY_F6)
	key(KEY_LEFT)
	check(lab.tick==4499,"frame")
	key(KEY_ESCAPE)
	key(KEY_F9)
	await capture("stats")
	print("SHOOTING UI FAILURES ",errors)
	quit(errors)
