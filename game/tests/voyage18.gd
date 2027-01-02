extends SceneTree
const Model=preload("res://campaign/voyage18/model.gd")
const Story=preload("res://campaign/voyage18/story.gd")
const Pilot=preload("res://campaign/voyage18/pilot.gd")
const Store=preload("res://campaign/voyage18/storage.gd")
const MAIN=[[0,0,1,0],[1,1,0,1],[0,0,0,0],[1,1,2,1],[0,0,1,0]]
var bad=0
var flown=[0,0,0,0]
var saves=0
var used={}
var checks=0
var folder

func verify(ok,context):
	checks+=1
	if not ok:
		bad+=1
		if bad<=12: printerr("FAIL ",context)

func _initialize():
	folder="user://checks18/"+str(Time.get_ticks_usec())+"-"+str(randi())
	var source=OS.get_environment("PLAN_DIR")
	if source=="": source=ProjectSettings.globalize_path("res://").path_join("../기획/본편 개발 기획")
	var fixture=JSON.parse_string(FileAccess.get_file_as_string(source.path_join("본편_다섯_항해_검증값.json")))
	for n in 5:
		for gear in 3: run_one(fixture.examples[n],n,gear)
	all_events(fixture)
	limits()
	random_pairs()
	random_runs()
	rescue_returns()
	recovery()
	print("CHECKS ",checks," errors ",bad," courses ",flown," saved ",saves," pool ",used.size())
	quit(1 if bad else 0)

func drive(m):
	var flight=Pilot.new(m)
	var c=flight.c
	c.start()
	var clicked=0
	for frame in 2200:
		var down=false
		if c.mode=="RUN" and clicked<c.rocks.size() and c.rocks[clicked][0]-c.time<0.44:
			c.press()
			clicked+=1
		elif c.mode=="FLAPPY" and c.y>c.target+52 and c.vy>0: c.press()
		elif c.mode=="SHOOTING": down=c.y>c.gun_y()-10
		flight.step(1.0/120.0,down)
		if c.result: break
	verify(flight.outcome()>0,[m.id,m.s.event,c.mode,c.result,c.y])
	flown[m.s.mode]+=1
	return maxi(1,flight.outcome())

func run_one(ex,n,gear):
	var m=Model.new()
	var store=Store.new(folder+"/case"+str(n))
	var original=ex.gear==m.GEAR[gear]
	var row=MAIN[n]
	for turn in 230:
		var a=0
		var s=m.s
		var step=ex.steps[s.cursor]
		if m.phase=="ending": break
		if m.phase!="course":
			var view=Story.read(m)
			verify(view.actions.size()==m.count(),[m.id,m.phase,view.actions])
		match m.phase:
			"main":
				match m.id:
					"P-3": a=gear
					"1-2": a=row[1]
					"2-2": a=row[2]
					"2-3": a=row[3]
					"4-4":
						verify(m.can_talk()==ex.swaps[gear].elig,[n,gear,"truce"])
						a=1 if m.can_talk() and not ex.seekTruce else 0
			"rescue": a=row[0]
			"route":
				verify(s.offers==step.offers,[s.offers,step.offers])
				a=s.offers.find(step.event)
			"site": a=int(step.approach)-1 if step.approach else 0
			"decision": a="ABC".find(step.choice)
			"course": a=drive(m)
		if not m.push(a):
			verify(false,[m.id,m.phase,a])
			return
		if original:
			var ok=store.save_game(m)
			verify(ok,[m.id,m.phase,"save"])
			if ok:
				var r=store.load_game()
				verify(r!=null and JSON.stringify(r.s)==JSON.stringify(m.s),[m.id,"load"])
				m=r
				saves+=1
	var swap=ex.swaps[gear]
	verify(m.phase=="ending" and m.s.ending==swap.end and m.s.T==swap.talk and PackedInt32Array(m.s.v)==PackedInt32Array(swap.v),[n,gear,m.s.ending,m.s.v,swap])
	verify(m.s.history.size()==35 and m.s.visits==18 and m.s.used.size()==36,[n,"length"])
	if original:
		for k in m.s.history.size():
			for field in ["id","v","bond","W","T","chain","log"]:
				if field in ex.steps[k]:
					verify((PackedInt32Array(m.s.history[k].v)==PackedInt32Array(ex.steps[k].v)) if field=="v" else (m.s.history[k][field]==ex.steps[k][field]),[k,field,m.s.history[k],ex.steps[k]])
		print(ex.name," ",m.s.ending," ",m.s.v," ",m.s.bond," ",m.s.W," ",m.s.T," ",m.s.chain)
		verify(store.archive(),"archive")

func all_events(fixture):
	var count=0
	var routes=0
	for key in fixture.events:
		var base=Model.new()
		var e=base.data.events[key]
		verify(e.name and e.signal and e.go and e.truth and e.intro,key)
		for z in maxi(1,e.ways.size()):
			var m=Model.new()
			m.s.gear=1
			m.s.cursor=ORDER_INDEX(key)
			m.s.phase="site"
			m.s.event=key
			m.push(z if e.ways else 0)
			if m.phase=="course":
				verify(not (m.s.mode==3 and int(key.substr(1))<=34),key)
				m.push(drive(m))
				if m.phase=="recover": m.push(0)
			for i in e.options.size():
				var old=m.s.duplicate(true)
				var dest=fixture.events[key].results["ABC"[i]]
				m.push(i)
				verify(m.phase=="effect" and m.s.visits==1 and m.s.book.back().key==dest.journal,key)
				for axis in 5:
					verify(m.s.v[axis]==dest.delta[axis]+(fixture.events[key].approachDeltas[z][axis] if e.ways else 0),key)
				m.s=old
				routes+=1
				if not z: count+=1
	verify(count==225,count)
	print("EVENTS ",count," / approaches ",routes)

func ORDER_INDEX(key):
	var n=int(key.substr(1))
	return 4 if n<=34 else (19 if n<=65 else 30)

func limits():
	verify(Model.resolve([3,5,5,1,0],1,false,false,0)=="D","D tie")
	verify(Model.resolve([3,5,5,1,0],2,false,false,0)=="C","C tie")
	verify(Model.resolve([0,0,0,5,3],0,false,false,4)=="E","E gate")
	verify(Model.resolve([0,0,0,5,2],0,false,false,4)=="B","E miss")
	verify(Model.resolve([5,5,0,0,0],2,true,false,0)=="A","A tie")
	verify(Model.resolve([5,6,0,0,0],2,true,false,0)=="C","C")
	verify(Model.resolve([5,6,0,0,0],2,true,true,0)=="A","A")
	var m=Model.new()
	m.s.gear=2
	m.s.v=[2,0,0,2,2]
	verify(not m.can_talk(),"resistor low")
	m.s.v[4]=3
	verify(m.can_talk(),"resistor")
	m.s.gear=1
	verify(not m.can_talk(),"compass low")
	m.s.v[3]=3
	verify(m.can_talk(),"compass")

func random_pairs():
	for seed_index in range(1,1001):
		var m=Model.new(seed_index)
		for k in range(1,19):
			m.s.chain=(1 if k<=12 else (2 if k<=16 else 3)) if seed_index%2==0 else 0
			var p=m.pair(k)
			verify(p.size()==2 and p[0]!=p[1] and p==m.pair(k),p)
			for key in p:
				verify(not key in m.s.used,[k,key])
				m.s.used.append(key)
				used[key]=1
			if k==7: verify("S10" in p,p)
			if k==12: verify(("S58" in p)==(m.s.chain==1),p)
			if k==16 and m.s.chain==2: verify("S73" in p,p)
			if k==18: verify(("S87" in p)==(m.s.chain==3),p)
	verify(used.size()==88,used.size())

func random_runs():
	var seen={}
	for seed_index in range(1,61):
		var m=Model.new(seed_index)
		var rng=RandomNumberGenerator.new()
		rng.seed=seed_index
		for turn in 230:
			if m.phase=="ending": break
			var a=rng.randi_range(0,m.count()-1)
			match m.phase:
				"course":
					verify(m.s.mode!=3 or m.s.cursor>16,"early shooting")
					a=1
				"confirm":
					a=0
				"route":
					var original=m.s.offers.duplicate()
					m.push(0)
					m.push(1)
					verify(m.s.offers==original and m.phase=="route","route cancel")
				"effect":
					seen[m.s.event]=true
			verify(m.push(a),[seed_index,m.phase])
		verify(m.s.visits==18 and m.s.used.size()==36 and m.phase=="ending",seed_index)
		var restored=Model.new(seed_index,m.run_id)
		for a in m.tape: restored.push(a)
		verify(JSON.stringify(restored.s)==JSON.stringify(m.s),"random replay")
	print("RANDOM 60 completed, visited ",seen.size()," different events")

func rescue_returns():
	for a in 3:
		var m=Model.new()
		m.s.gear=0
		m.s.event="S07"
		m.s.phase="decision"
		m.s.cursor=7
		m.push(a)
		m.push(0)
		verify(m.s.offers==["S31","S29"],"interlude")
		for step in [0,0,0,0,0,0]: m.push(step)
		verify(m.id=="1-3" and m.phase=="course" and (7 in m.s.support)==(a<2),"rescue aid")
		var before=m.s.v.duplicate()
		m.push(0)
		m.push(0)
		verify((7 in m.s.support)==(a<2) and m.s.v==before and m.s.visits==2,"retry reward")
		m.push(1)
		m.push(0)
		var line=m.s.book[2]
		verify(line.key=="LOG_S07_"+"ABC"[a] and (("고맙습니다" in line.reply)==(a==0)),"captain radio")
		verify((line.reply!="")==(a<2),"no unsaved reply")

func recovery():
	var m=Model.new()
	var store=Store.new(folder+"/recovery")
	m.push(0)
	m.push(0)
	for j in 2:
		m.push(0)
		verify(m.s.visits==0 and m.phase=="retry","failure")
		m.push(j)
	verify(m.s.assist,"assistance")
	m.push(drive(m))
	verify(m.phase=="recover","recovery")
	verify(store.save_game(m),"save1")
	m.push(0)
	verify(store.save_game(m),"save2")
	FileAccess.open(store.slot(1),FileAccess.WRITE).store_string("broken")
	var r=store.load_game()
	verify(r!=null and r.phase=="recover" and store.notice!="","fallback")
	FileAccess.open(store.slot(0),FileAccess.WRITE).store_string("broken")
	verify(store.load_game()==null and store.blocked,"dual corruption")
	verify(store.save_game(Model.new()),"archive damaged")
