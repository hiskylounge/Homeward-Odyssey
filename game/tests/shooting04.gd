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
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/SHOOTING04_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="": quit(2); return
	lab=load("res://modes/shooting/shooting.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	for fast in [false,true]:
		var targeted=lab.load_stage(7)
		targeted.fleet=[0,0,1,1]
		var sim=lab.Motion.new(targeted,lab.tuning.values,fast)
		sim.hunt.waves[0].at=3.123
		sim.hunt.waves[0].heights=[400]
		sim.advance(3.13)
		var u=sim.hunt.units[0]
		var lock=Vector2(sim.x,sim.sample(3.123)[0])
		var arrival=u.since+(u.origin.x-sim.x)/u.approach
		sim.combat.enabled=false
		sim.press()
		sim.advance(0.5)
		check(absf(sim.y-lock.y)>100 and u.pos(arrival).distance_to(lock)<0.001,"fixed aim")
		check(u.velocity.y>0 and u.pos(arrival+0.1).y>lock.y,"straight through")
	var clock=lab.Motion.new(lab.load_stage(10),lab.tuning.values,false)
	var h=clock.hunt
	h.waves=[{"at":20.0}]
	h.reinforcements.interval=0
	for pair in [[12,16],[16,18],[17,17]]:
		h.reserve_extra(clock,pair[0])
		check(h.extra_at==pair[1],"threshold")
	h.extra_at=INF
	h.reinforcements.interval=3
	h.previous=10
	h.waves=[{"at":14.0}]
	h.reserve_extra(clock,12)
	check(h.extra_at==INF,"minimum spacing")
	h.waves=[]
	h.reserve_extra(clock,52)
	check(h.extra_at==56,"last interval")
	for n in [10,11,12]:
		var data=lab.load_stage(n)
		data.erase("fleet")
		for fast in [false,true]:
			for attack in [true,false]:
				var path=lab.Planner.plan(data,lab.tuning.values,fast,int(attack))
				var m=lab.Planner.replay(data,lab.tuning.values,fast,path,attack)
				print(n," ",fast," ",attack," ",m.outcome," ",m.t," ",m.hunt.extra_count," ",m.hit_ids)
				check(m.outcome=="success","route")
				if attack: check(m.hunt.extra_count>0,"reinforcement")
	for i in 5: key(KEY_DOWN)
	check(lab.stage.id=="SHOOTING-12","select")
	await capture("menu")
	key(KEY_V)
	for i in 20:
		await process_frame
		if lab.mode!="search": break
	check(lab.mode=="map","map")
	await capture("map")
	print("SHOOTING04 FAILURES ",errors)
	quit(errors)
