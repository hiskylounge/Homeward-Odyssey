extends SceneTree
const Voyage = preload("res://campaign/route8/voyage.gd")
const Storage = preload("res://campaign/route8/storage.gd")
const CASES = "res://tests/route8_cases.json"
class Broken extends Storage:
	func write(): return false

var errors = 0
var checks = 0
func check(ok, label):
	checks += 1
	if not ok:
		errors += 1
		if errors < 12: printerr("FAIL ",label)

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	run.call_deferred()

func run():
	first_actions()
	physics()
	scoring()
	var inputs = 0
	var cases = JSON.parse_string(FileAccess.get_file_as_string(CASES)).scenarios
	for row in cases:
		var store = Storage.new("user://qr8_" + str(int(row.id)))
		check(store.commit("$new",0),"new")
		for key in row.route:
			var rev = store.model.s.rev
			check(store.commit(key,rev),[store.model.s.phase,key,store.note])
			check(not store.commit(key,rev),"stale")
			var before = JSON.stringify(store.model.s)
			check(store.restore() and JSON.stringify(store.model.s)==before,"read")
			inputs += 1
		check(JSON.stringify(JSON.parse_string(JSON.stringify(store.model.summary()))) == JSON.stringify(row.expected),[row.id,store.model.summary(),row.expected])
		check(JSON.stringify(store.model.s.flags) == JSON.stringify(row.flags),["flags",row.id])
		if row.id == 1:
			for j in 2:
				var file = FileAccess.open(store.slot(store.bank), FileAccess.WRITE)
				file.store_string("{")
				file.close()
				if j == 0: check(store.restore() and store.model.s.phase == "review","previous")
				else: check(not store.restore() and store.blocked and not store.commit("$new",store.model.s.rev),"blocked")
	var v = Voyage.new()
	var unwritable = Broken.new()
	check(not unwritable.commit("$new",0) and unwritable.model.s.rev == 0,"rollback")
	check(not v.proceed("next"),"bad action")
	check(inputs == 487,"coverage")
	print("Route8 checks ",checks," / ",inputs," inputs / errors ",errors)
	quit(1 if errors else 0)


const Course = preload("res://campaign/route8/course.gd")

func simulate(key,mode,aim,previous_hit=false):
	var c = Course.new(key,mode,previous_hit)
	c.start()
	var fired = {}
	for tick in 900:
		var down = false
		if aim != null:
			if mode == "RUN":
				for rock in c.rocks:
					if c.time >= rock[0]-0.41 and not fired.has(rock[0]):
						c.press()
						fired[rock[0]] = true
			elif mode == "FLAPPY":
				if c.y>aim+31 and c.vy>=0: c.press()
			elif mode == "SHOOTING":
				down = c.y > aim
		c.tick(1.0/60,down)
		if c.result: break
	return c.result

func physics():
	var model = Voyage.new()
	for name in model.data.nodes:
		var n = model.data.nodes[name]
		if n.mode == "RUN":
			check(simulate(name,n.mode,0)==n.actions[0].key,"jump "+name)
			check(simulate(name,n.mode,null)==n.actions[1].key,"trip "+name)
		elif n.mode == "FLAPPY":
			check(simulate(name,n.mode,Course.GATES[name][0])==n.actions[0].key,"gate "+name)
			check(simulate(name,n.mode,null)==("wreck" if name in Voyage.RETRY else n.actions[1].key),"crash "+name)
	check(simulate("first","FLAPPY",477.0)=="miss","low marker miss")
	check(simulate("second","FLAPPY",610.0)=="miss","high marker miss")
	check(simulate("hook","FLAPPY",394.0)=="miss","hook too high")
	check(simulate("shot","SHOOTING",null)=="clear","dodge")
	check(simulate("shot","SHOOTING",395.0)=="hit","exposed")
	check(simulate("fire","SHOOTING",416.0)=="pass","shoot")
	check(simulate("fire","SHOOTING",null,true)=="wreck","gun timeout")
	check(simulate("unlock","SHOOTING",416.0)=="open","lock")
	check(simulate("unlock","SHOOTING",null)=="fail","lock timeout")
	var c = Course.new("sea","RUN")
	c.start()
	c.press()
	c.tick(0.06,false)
	c.press()
	c.tick(0.06,false)
	var before = c.vy
	c.press()
	check(c.jumps==2 and c.vy==before,"only two jumps")
	for a in ["26","read","next","05","carry","safe","story","next","17","rest","bench","ok","next","21","prepare","voice","next","31","hit","miss"]:
		check(model.proceed(a),a)
	check(model.s.phase=="ring" and model.s.offered==["31"],"tow locked route")
	for a in ["wreck","again","wreck","again","wreck"]: check(model.proceed(a),a)
	check(not model.proceed("again"),"no further attempts")
	check(model.proceed("end") and model.s.journal.size()==4 and model.s.sites.size()==1,"tow never handed off")

func scoring():
	var v = Voyage.new()
	v.s.v = [3,0,0,3,3]
	v.s.recent = [0,4,3]
	check(v.ranked()==[3,4] and v.ranked(true)==[3,4,0],"tie")
	v.s.v = [0,0,0,0,0]
	check(v.ranked().is_empty(),"no leader")
	v.s.v = [10,7,1,1,1]
	check(v.ranked()==[0],"15 percent inclusive")
	v.s.v = [10,7,1,1,2]
	check(v.ranked()==[0,1],"less than 15 percent")

# Both the old two-step saves and the new one-action interface must replay.
func first_actions():
	var store = Storage.new("user://encounter_first")
	check(store.commit("$new",0),"fresh encounter")
	check(not store.commit("hello",0,"30") and store.model.s.chosen==[],"wrong scene cannot commit")
	check(not store.commit("save",0,"07") and store.model.s.trail==[],"unoffered scene")
	check(store.commit("hello",0,"26"),"answer in one input")
	check(store.restore() and store.model.s.trail==["26","hello"] and store.model.s.journal.size()==1,"reload direct answer")
	check(not store.commit("read",0,"26"),"stale first action")
	var fail = Broken.new()
	check(not fail.commit("read",0,"26") and fail.model.s.chosen==[] and fail.model.s.journal==[],"atomic rollback")
	check(store.commit("$new",2) and store.commit("look",0,"30"),"optional scene")
	check(store.restore() and store.model.s.chosen[0].closed==["26"] and store.model.s.phase=="result","alternate only")
	check(store.commit("$new",2) and store.commit("26",0),"previous release stopped on arrival")
	check(store.restore() and store.commit("read",1) and store.model.s.journal.size()==1,"resume pre-update")
	var cases = JSON.parse_string(FileAccess.get_file_as_string(CASES)).scenarios
	for row in cases:
		var sim = Storage.new("user://first_"+str(int(row.id)))
		check(sim.commit("$new",0),"fresh branch")
		var keys = row.route.duplicate()
		while keys:
			var action = keys.pop_front()
			var at = ""
			if sim.model.s.phase=="route" and action not in ["31","16"]:
				at = action
				action = keys.pop_front()
			if not sim.commit(action,sim.model.s.rev,at):
				check(false,["bad action",row.id,at,action])
				break
		check(sim.restore() and sim.model.s.trail==row.route,"branch replay "+str(row.id))
		check(JSON.parse_string(JSON.stringify(sim.model.summary()))==row.expected,"branch outcome "+str(row.id))
