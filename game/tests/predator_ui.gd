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
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/SHOOTING02_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="": quit(2); return
	lab=load("res://modes/shooting/shooting.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	for i in 3: key(KEY_UP)
	check(lab.stage.id=="SHOOTING-04","first")
	await capture("menu")
	key(KEY_DOWN)
	key(KEY_ENTER)
	for i in 180: lab.step()
	while lab.tick<339 and lab.mode=="play":
		if lab.tick%57==0: key(KEY_SPACE)
		lab.step()
	check(lab.m.hunt.phase=="charge","charge")
	var aim=lab.m.hunt.locked
	await capture("charge")
	for i in 21: lab.step()
	check(lab.m.hunt.locked==aim and lab.m.hunt.phase=="dash","dash")
	await capture("dash")
	while lab.mode=="play": lab.step()
	for i in 43: lab._physics_process(1.0/60)
	var cause=lab.m.outcome
	var events=lab.m.combat.events.duplicate(true)
	lab.last=lab.read_json(lab.LAST)
	key(KEY_F4)
	while lab.mode=="play": lab.step()
	check(lab.m.outcome==cause and events==lab.m.combat.events,"disk replay")
	for i in 43: lab._physics_process(1.0/60)
	key(KEY_ESCAPE)
	key(KEY_DOWN)
	key(KEY_V)
	for i in 10:
		await process_frame
		if lab.mode!="search": break
	check(lab.routes.size()==2 and lab.mode=="map","checks")
	await capture("map")
	key(KEY_TAB)
	check(lab.m.hunt.kills==0,"dodge")
	key(KEY_TAB)
	check(lab.m.hunt.kills>0 and lab.m.hunt.blocked>0,"combat")
	key(KEY_ENTER)
	while lab.mode=="play": lab.step()
	for i in 31: lab._physics_process(1.0/60)
	await capture("result")
	print("HUNTER UI FAILURES ",errors)
	quit(errors)
