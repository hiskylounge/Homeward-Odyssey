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
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/SHOOTING03_v0121_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="": quit(2); return
	lab=load("res://modes/shooting/shooting.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	key(KEY_C)
	key(KEY_4)
	check(lab.mode=="fleet" and lab.fits_fleet(),"mixed")
	await capture("settings")
	key(KEY_ENTER)
	check(lab.stage.get("fleet")==[3,4,3,2],"apply")
	await capture("menu")
	lab.fleet_saved=lab.read_json(lab.FLEETS)
	check(lab.load_stage(7).fleet==[3,4,3,2],"read")
	for n in [7,8,9]:
		for fast in [false,true]:
			for config in [[0,0,0,1],[3,4,3,2],[0,8,0,1],[0,0,8,1],[6,0,0,1],[10,12,14,6]]:
				var data=lab.load_stage(n)
				data.fleet=config
				var m=lab.Motion.new(data,lab.tuning.values,fast)
				var f=m.hunt
				# Run the complete schedule without player contact or kills.
				for step in 1000:
					var t=f.boundary()
					if t>=m.target: break
					m.t=t
					f.settle(m,t)
				check(f.counts==config.slice(0,3) and f.peak<=config[3],"schedule "+str([n,fast,config,f.counts,f.peak]))
				check((f.emitted==0)==(config[0]==0),"weapon")
	for kind in [1,2]:
		var data=lab.load_stage(7)
		data.fleet=[0,1,0,1] if kind==1 else [0,0,1,1]
		var m=lab.Motion.new(data,lab.tuning.values,false)
		m.hunt.waves[0].at=3
		m.hunt.waves[0].heights=[400]
		m.advance(3.2)
		var unit=m.hunt.units[0]
		check(unit.pos(m.t).y==400 if kind==1 else unit.pos(m.t).y>400,"motion")
	# Two hulls at identical coordinates share one incoming shot.
	var overlap=lab.load_stage(7)
	overlap.fleet=[0,2,0,2]
	var battle=lab.Motion.new(overlap,lab.tuning.values,false)
	for wave in battle.hunt.waves:
		wave.at=3
		wave.heights=[540]
	battle.advance(3.01)
	battle.combat.fire(battle.t,Vector2(1790,540),battle.field)
	battle.advance(0.15)
	check(battle.hunt.peak==2 and battle.hunt.kills==1,"one projectile one kill")
	key(KEY_ENTER)
	while lab.mode=="play" and lab.tick<342:
		if lab.tick>=0 and lab.tick%57==0: key(KEY_SPACE)
		lab.step()
	await capture("game")
	while lab.mode=="play": lab.step()
	var events=lab.m.combat.events.duplicate(true)
	for i in 31: lab._physics_process(1.0/60)
	key(KEY_ESCAPE)
	lab.last=lab.read_json(lab.LAST)
	key(KEY_F4)
	while lab.mode=="play": lab.step()
	check(events==lab.m.combat.events,"replay")
	for i in 31: lab._physics_process(1.0/60)
	key(KEY_ESCAPE)
	key(KEY_C)
	key(KEY_D)
	key(KEY_ENTER)
	check(not lab.stage.has("fleet"),"reset")
	print("FLEET UI FAILURES ",errors)
	quit(errors)
