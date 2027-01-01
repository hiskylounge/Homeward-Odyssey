extends SceneTree
## Production bridge, real storage and deterministic collisions. No player saves.
const Bridge = preload("res://campaign/route8/bridge.gd")
const Store = preload("res://campaign/route8/storage.gd")
const Scenes = preload("res://campaign/route8/encounters.gd")
const Course = preload("res://campaign/route8/course.gd")
const PRIOR = "26 hello next 03 run miss next 17 gift bench slip next 21 prepare beep next 31 hit hit ack look next 09 line next 07 sand run next 16 clear pass read next s61 ready hold look review"
var errors = 0
var checks = 0
var ship
var output = OS.get_environment("HO_CAPTURE")

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	run.call_deferred()

func check(ok,note):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ",note)

func replay(m,path):
	for key in path.split(" ",false):
		check(m.proceed(key),[m.s.phase,key])

func snap(label):
	await process_frame
	await process_frame
	if not output or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,label)

func click(key):
	for item in ship.regions:
		if item[1]!=key: continue
		var e = InputEventMouseButton.new()
		e.position = item[0].get_center()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		root.push_input(e,true)
		e = e.duplicate()
		e.pressed = false
		root.push_input(e,true)
		return
	check(false,["missing",key,ship.model.s.phase])

func run():
	var normal = Store.new()
	normal.restore()
	check(not normal.commit("$rescue",0),"locked in normal")
	check(normal.commit("$new",normal.model.s.rev),"fresh")
	var baseline = normal.model.s.run
	var old = Store.new("user://legacy")
	old.restore()
	var m = old.model
	m.reset("same")
	replay(m,PRIOR)
	check(old.write() and old.restore(),"legacy disk")
	check(m.s.ending=="진" and m.s.sites.size()==2 and m.s.v==[2,1,0,2,2],"tie")
	var lines = {}
	for page in m.s.journal:
		var thought = Scenes.reflection(m.s,page)
		check(thought and not lines.has(thought),thought)
		lines[thought] = true
	check("나눠" in Scenes.review_line(m.s,m.s.journal[2]),"gift")
	check("대열" in Scenes.review_line(m.s,m.s.journal[5]),"line")
	check("혼자" in Scenes.review_line(m.s,m.s.journal[6]),"sand")
	for name in m.data.signals: check(Scenes.CALLS.has(name),name)
	for start in ["26 hello next 03 run","26 hello next 05 carry","26 hello next 03 leave next 17 gift bench","26 hello next 05 back next 17 rest handle"]:
		for outcome in ["withdraw","second_fall","success"]:
			m.reset("branch")
			replay(m,start)
			var phase = m.s.phase
			var c = Course.new(phase,"RUN")
			c.start()
			while not c.result: c.tick(1.0/60,false)
			check(c.time>=3.5 and c.obstacle==0,"first rock")
			var before=m.s.v.duplicate()
			check(old.commit("stumble",m.s.rev) and old.restore(),"retry stored")
			check(m.s.phase=="footing" and m.s.v==before,"no duplicate points")
			check(("잡았네요" in Scenes.stumble(m.s)[1])==("gift" in m.s.trail),"hand")
			if outcome=="withdraw":
				check(old.commit(outcome,m.s.rev) and old.restore() and m.s.phase=="result","leave")
			else:
				check(old.commit("climb",m.s.rev) and old.restore() and m.s.phase==phase,"try")
				check(not m.can_recover() and not m.proceed("stumble"),"limit")
				c=Course.new(phase,"RUN")
				c.start()
				while not c.result:
					if outcome=="success" and c.jump_in()>0.42 and c.jump_in()<=0.44 and not c.jumps: c.press()
					c.tick(1.0/60,false)
				check((c.result==m.FOOTHOLDS[phase])==(outcome=="second_fall"),"retry result")
				check(old.commit(c.result,m.s.rev) and old.restore(),"retry save")
			if phase in ["bench","handle"]:
				check(m.s.v==before and (phase in m.s.flags)==(outcome=="success"),"clue")
			check(m.s.longest<=2 and m.s.modes.size()==1,"visit count")
	ship = Bridge.new()
	ship.practice=true
	root.add_child(ship)
	ship.quiet=true
	await snap("reward")
	check(ship.items==["spare","waive","pump"] and ship.model.s.phase=="pay","reward start")
	check(ship.model.s.rep==2 and ship.model.s.journal.size()==6 and ship.model.s.sites.size()==3,"anchor")
	var anchor = ship.model.s.trail.duplicate()
	check(ship.store.restore() and anchor==ship.model.s.trail,"practice resume")
	check(normal.restore() and normal.model.s.run==baseline and normal.model.s.rev==0,"isolation")
	click("pump")
	await snap("confirm")
	click("@ok")
	await snap("refusal")
	click("next")
	await snap("settle")
	click("repair")
	await snap("service")
	check("repair" in ship.model.s.flags and ship.model.s.i==8 and ship.store.restore(),"drawings")
	ship.back()
	await snap("pause")
	click("$rescue")
	await snap("replay")
	check(ship.model.s.trail==anchor and ship.model.s.rep==2,"clean practice")
	click("waive")
	await snap("thanks")
	click("next")
	await snap("scout")
	check(ship.model.s.rep==3 and "waive" in ship.model.s.flags,"scout")
	click("@other")
	await snap("scout2")
	check(ship.pending_port()=="04","scout Tab")
	for pair in [["spare watch next",2],["waive next",3],["pump next repair",1],["pump next cancel",2],["pump next keep",1]]:
		check(ship.store.commit("$rescue",ship.model.s.rev),"reseed")
		m=ship.model
		replay(m,pair[0]+" 16 clear pass read next s61 ready hold look review")
		check(m.s.ending=="진" and m.s.rep==pair[1] and m.s.sites.size()==3,pair)
		check(("mail" in m.s.flags)==("keep" in pair[0] or "repair" in pair[0]),"reply")
		check(ship.store.write() and ship.store.restore(),"finish reload")
		if "repair" in pair[0]:
			ship.show_scene()
			ship.open_log(7)
			await snap("repair")
	check(normal.restore() and normal.model.s.run==baseline,"no spill")
	ship.queue_free()
	await process_frame
	ship = Bridge.new()
	root.add_child(ship)
	ship.quiet=true
	m = ship.model
	for pair in [["hello","26 hello next"],["tow",PRIOR.split("ack")[0]],["review",PRIOR],["jump","26 hello next 03 run"],["fall","26 hello next 03 run miss next 17 gift bench stumble"]]:
		m.reset("run")
		replay(m,pair[1])
		ship.show_scene()
		if pair[0]=="jump":
			ship.start_course()
			ship.course.time=3.32
		await snap(pair[0])
	click("climb")
	await snap("again")
	check(m.s.phase=="bench" and not m.can_recover(),"click recovery")
	click("@launch")
	for frame in 320:
		await physics_frame
		if ship.layer=="pause": ship.back()
		if m.s.phase=="result": break
	check(m.s.phase=="result" and m.s.trail.back()=="slip","second crash")
	print("Route8 v0.13 checks ",checks," / errors ",errors)
	quit(1 if errors else 0)
