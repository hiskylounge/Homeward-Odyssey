extends SceneTree
var lab
var errors=0
func _init(): run.call_deferred()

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
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/SHOOTING03_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="": quit(2); return
	lab=load("res://modes/shooting/shooting.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	check(lab.stage.id=="SHOOTING-07","menu")
	await capture("menu")
	key(KEY_F2)
	key(KEY_D)
	key(KEY_UP)
	key(KEY_UP)
	key(KEY_LEFT)
	check(lab.tuning.values.enemy_break==0,"switch")
	await capture("settings")
	key(KEY_D)
	key(KEY_ENTER)
	key(KEY_V)
	for i in 10:
		await process_frame
		if lab.mode!="search": break
	check(lab.routes.size()==2 and lab.mode=="map","verify")
	key(KEY_TAB)
	await capture("map")
	key(KEY_ENTER)
	while lab.tick<255 and lab.mode=="play": lab.step()
	check(lab.m.hunt.charging(),"charge")
	await capture("charge")
	while lab.tick<294 and lab.mode=="play": lab.step()
	check(lab.m.hunt.missiles.size()==1,"active")
	await capture("fire")
	while lab.tick<589 and lab.mode=="play": lab.step()
	await capture("exit")
	while lab.mode=="play": lab.step()
	for i in 31: lab._physics_process(1.0/60)
	await capture("result")
	key(KEY_ESCAPE)
	key(KEY_DOWN)
	key(KEY_DOWN)
	key(KEY_ENTER)
	while lab.mode=="play":
		if lab.tick>=0 and lab.tick%57==0: key(KEY_SPACE)
		lab.step()
	var events=lab.m.combat.events.duplicate(true)
	check(lab.m.outcome=="success" and lab.m.hunt.broken>0,"live")
	for i in 31: lab._physics_process(1.0/60)
	lab.last=lab.read_json(lab.LAST)
	key(KEY_F4)
	while lab.mode=="play": lab.step()
	check(events==lab.m.combat.events,"file replay")
	print("MACHINE UI FAILURES ",errors)
	quit(errors)
