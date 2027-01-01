extends SceneTree
## Replay both public alternatives and unavailable actions. Exercise course
## physics directly too, including collisions a successful pilot never sees.
const Voyage = preload("res://campaign/route8/voyage.gd")
const Store = preload("res://campaign/route8/storage.gd")
const Course = preload("res://campaign/route8/course.gd")
const Scenes = preload("res://campaign/route8/encounters.gd")
const FIELD = {"compass":"handle","translator":"bench","booster":"upper","stabilizer":"knock"}
const RIG = {"compass":"beep","translator":"voice","booster":"burst","stabilizer":"tension"}
const TO_SEA = "26 read next 05 carry safe"
const TO_FIELD = "26 read next 05 gate meet next 17 gift"
const TO_TOW = TO_FIELD+" leave next 21 prepare"
const TO_SHOT = " hit hit ack look next 09 line next 07 save hook pump next repair 16"
var checks = 0
var errors = 0
var path = "user://campaign/r14/"

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	call_deferred("run")

func check(ok,note):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",note)

func replay(m,keys):
	for key in keys.split(" ",false):
		if not m.proceed(key):
			check(false,[m.s.gear,m.s.phase,key])
			return
		check(true,key)

func disabled(m,keys):
	var prior = m.s.duplicate(true)
	for key in keys.split(" "):
		check(not m.proceed(key) and prior==m.s,["unavailable",m.s.gear,m.s.phase,key])

func same_checkpoint(store):
	var cold = Store.new(store.folder)
	check(cold.restore() and cold.model.s==store.model.s,["cold",store.model.s.gear,store.model.s.phase])
	check(cold.model.choices()==store.model.choices(),["restore choices",store.model.s.phase])

func course(phase,device,flags={}):
	var c = Course.new(phase,"SHOOTING" if phase in ["shot","fire","unlock"] else ("RUN" if phase=="bench" else "FLAPPY"))
	c.configure({"phase":phase,"gear":device,"flags":flags})
	c.start()
	return c

func physics():
	var normal = course("first","compass")
	check(normal.target==635.0 and normal.radius==123.0 and course("second","compass").target==439.0,"standard markers")
	check(normal.warn_early and not course("first","translator",{"voice":true}).warn_early,"cue timing")
	check(not course("first","stabilizer",{"tension":true}).warn_early,"tension instead of early cue")
	check(course("second","booster",{"burst":true}).vy < -300,"impulse")
	var front = course("shot","compass")
	check(front.duration==3.2 and front.launch_at==0.62,"standard flight")
	var low = course("shot","booster",{"dive":true})
	check(low.y>front.y and not low.shield and not course("fire","booster",{"dive":true}).shield,"dive consumes shield")
	for key in ["hook","bench","copy","cart","unlock"]:
		check(not course(key,"booster").shield,["local",key])
	for key in ["first","second","solo","ring"]:
		var c = course(key,"booster")
		check(c.shield and not course(key,"booster",{"burst":true}).shield,"shield or burst")
		c.y = c.MAX_Y+10
		c.tick(0.016,false)
		check(c.spent and not c.shield and not c.result and c.hurt==1.0,"absorbed")
		c.y = c.MAX_Y+10
		c.tick(0.016,false)
		check(not c.result,"cooldown")
		c.hurt=0
		c.y=c.MAX_Y+10
		c.tick(0.016,false)
		check(c.result=="wreck","second hit")
	var miss = course("first","booster")
	miss.y=300
	miss.time=miss.duration
	miss.tick(0.016,false)
	check(miss.spent and miss.result=="miss","shield cannot pass gate")
	var aimed = course("shot","booster")
	aimed.time=aimed.arrival_time()
	aimed.y=aimed.gun_y()
	aimed.tick(0.016,false)
	check(aimed.spent and aimed.result=="clear","first volley")
	var fight = course("fire","booster")
	for j in 3:
		fight.rounds.append(Vector2(fight.X,fight.y))
		fight.tick(0.016,false)
		check(fight.life==[2,1,0][j],"3 collisions")
		fight.hurt=0
	check(fight.result=="wreck","combat loss")

func alternatives(device):
	var store = Store.new(path+device)
	var m = store.model
	check(not store.commit("$equip/broken",0),"invalid item")
	check(store.commit("$equip/"+device,0),"new")
	same_checkpoint(store)
	var keep = store.slot(store.bank)
	var state = JSON.parse_string(FileAccess.get_file_as_string(keep))
	state.state.gear = "compass" if device=="translator" else "translator"
	var forged = keep+".test"
	var file = FileAccess.open(forged,FileAccess.WRITE)
	file.store_string(JSON.stringify(state))
	file.close()
	check(store.decode(forged).is_empty(),"changed item")
	replay(m,"26 read next")
	check(Scenes.preview(m.s,"05").contains("바다를 부른다")== (device=="translator"),"other signal")
	replay(m,"05 carry stumble")
	check(Scenes.stumble(m.s)[1].contains("속삭인다")== (device=="translator"),"no translated fallback")
	replay(m,"climb safe")
	if device=="translator":
		check(m.s.phase=="voice","talk")
		replay(m,"ask no")
		check(not "record" in m.s.flags,"declined")
	else:
		check(m.s.phase=="result" and m.s.rep==1 and m.s.sites.size()==1,"direct rescue")
		disabled(m,"ask yes greet story")
		check(not "번역기" in Scenes.recall(m.s,m.s.journal[1]),"no translator in memory")
	replay(m,"next 17 rest")
	var fields = ["handle","leave"] if device=="compass" else [FIELD[device],"handle","leave"]
	check(m.choices().map(func(a):return a.key)==fields,"exploration options")
	disabled(m,"furrow")
	var base = m.s.duplicate(true)
	for key in FIELD.values():
		if key not in fields: disabled(m,key)
	replay(m,FIELD[device]+" stumble")
	check(m.planet_hour("17")==0,"no bearing during exploration")
	check(store.write(),"save stumble")
	same_checkpoint(store)
	replay(m,"climb ok")
	check(m.s.flags.has(FIELD[device]) and m.s.v==base.v and m.s.rep==base.rep,"one clue and no bonus")
	disabled(m,"handle leave "+FIELD[device])
	m.s=base
	replay(m,FIELD[device]+" stumble withdraw")
	check(not m.s.flags.has(FIELD[device]),"no free clue")
	replay(m,"next 21 prepare")
	var rigs = ["beep","cancel"] if device=="compass" else [RIG[device],"beep","cancel"]
	check(m.choices().map(func(a):return a.key)==rigs,"tow alternatives")
	disabled(m,"high")
	for key in RIG.values():
		if key not in rigs: disabled(m,key)
	replay(m,"cancel prepare "+RIG[device]+" next 31")
	check(store.write(),"save tow")
	same_checkpoint(store)
	disabled(m,"absorb")
	replay(m,"miss miss solo look")
	check(not "handed" in m.s.flags and m.s.rep==1 and m.s.sites.size()==1,"no free rescue")
	m.reset("trial",device)
	replay(m,TO_TOW+" beep next 31")
	if device=="booster":
		check(store.commit("$equip/booster",m.s.rev),"shield run")
		replay(m,TO_TOW+" beep next 31")
		check(store.commit("absorb",m.s.rev),"spend")
		same_checkpoint(store)
		disabled(m,"absorb")
		replay(m,"wreck again")
		disabled(m,"absorb")
	replay(m,TO_SHOT.strip_edges())
	if device=="compass":
		check(m.s.phase=="shot","direct approach")
		disabled(m,"front outer dive")
	if device=="booster":
		disabled(m,"outer")
		replay(m,"front")
	if device=="booster":
		check(store.commit("absorb",m.s.rev),"fresh shield")
		check(store.commit("clear",m.s.rev),"end first volley")
		disabled(m,"absorb")
		same_checkpoint(store)
	else:
		disabled(m,"absorb")
		replay(m,"clear")
	replay(m,"pass read")
	if device=="stabilizer":
		check(m.s.phase=="echo" and "glyph" in m.s.flags,"common glyph before echo")
		replay(m,"leave_echo")
		check(not "compare" in m.s.flags,"comparison optional")
	check(m.s.phase=="result" and "mail" in m.s.flags and m.s.sites.size()==4,"repair followup")
	check("glyph" in m.s.flags and not "listen" in m.s.flags,"no stolen voice")

func endings(device,scenarios):
	for sc in scenarios:
		var m = Voyage.new()
		m.reset("fixture",device)
		for key in sc.route:
			if device!="translator":
				if key in ["ask","yes","no","listen","story"]: continue
				if key=="bench": key=FIELD[device]
				if key=="voice": key=RIG[device]
			if m.s.phase=="route":
				for port in m.s.offered:
					var bearing = m.planet_hour(port)
					check((bearing>=1 and bearing<=12) if device=="compass" else bearing==0,"only compass reveals location")
			if not m.proceed(key):
				check(false,[device,sc.id,m.s.phase,key])
				break
			if m.s.phase=="approach": replay(m,"front")
			if m.s.phase=="echo": replay(m,"compare")
		check(m.s.ending==sc.expected.ending and m.s.phase==sc.expected.phase,[device,sc.id,m.s.ending,sc.expected.ending])
		check(m.s.sites==sc.expected.protection and m.s.rep==sc.expected.reputation,[device,sc.id,"credit"])
		for rec in m.s.journal:
			check(Scenes.review_line(m.s,rec)!="" and Scenes.memory(m.s,rec).size()==3,["review",device,sc.id,rec.visit])

func run():
	path+=str(Time.get_ticks_usec())+"/"
	var src = OS.get_environment("HO_CASES")
	if not src: src="res://tests/route8_cases.json"
	var cases = JSON.parse_string(FileAccess.get_file_as_string(src)).scenarios
	var legacy = Store.new(path+"legacy")
	check(legacy.commit("$new",0),"legacy")
	replay(legacy.model,TO_SEA+" story next 17 rest bench")
	check(legacy.write(),"legacy slot")
	same_checkpoint(legacy)
	physics()
	for device in FIELD:
		alternatives(device)
		endings(device,cases)
	print("Route8 v0.14 checks ",checks," / ",cases.size()*4," routes / errors ",errors)
	quit(1 if errors else 0)
