extends RefCounted
const Encounters=preload("res://campaign/encounters.gd")
var events=Encounters.new()
var cfg
var book
var voyage

func setup(source,stories,nav):
	book=stories
	voyage=nav
	cfg=source.read("navigation/campaign")
	if source.error: return
	if not nav.valid_exploration() or not nav.valid_fuel_rules():
		source.error="항해 연료 설정 오류"
		return
	for key in ["act2","act3","act4"]:
		var amount=nav.policy.candidates_by_act.get(key)
		if amount==null: amount=nav.policy.get("default_candidates")
		if typeof(amount) not in [TYPE_FLOAT,TYPE_INT] or amount<1 or amount!=int(amount):
			source.error="항로 후보 수를 확인하세요. "+key
			return
	cfg.capacity=nav.policy.fuel_trial.capacity
	events.setup(source,book,nav,cfg)

func initialize(s):
	if s.has("run"): return
	s.run={"act":2,"leg":"","step":0,"jumps":0,"visits":0,"counts":[0,0,0],"done":{},"queue":[],
		"offers":[],"marks":{},"traits":{},"recent":[],"rep":0,"snapshot":0,"phase":"","plan":"","path":"",
		"resolved":[],"ending":"","loss":"","mode":"","end_result":"","locked":{}}
	for name in cfg.traits: s.run.traits[name]=0
	for system in cfg.gear:
		if not s.flags.has(system): s.flags[system]=false
	s.flags.merge({"joined":false,"together":false})
	if s.node=="A2-04" and not s.has("fuel"):
		s.fuel=5 if not s.flags.joined else 4 if s.flags.get("extra_fuel",false) else 3

func valid(s):
	var r=s.run
	if not r is Dictionary or not r.has_all(["act","leg","step","offers","done","queue","marks","traits","counts","ending","locked","phase","recent","path","jumps","visits","snapshot","mode","plan","resolved","loss","end_result","rep"]): return false
	if not r.recent is Array or not r.marks is Dictionary or not r.locked is Dictionary or not r.resolved is Array: return false
	if typeof(r.step) not in [TYPE_INT,TYPE_FLOAT] or r.step!=int(r.step) or r.step<0: return false
	if r.path not in ["","A","B","C"] or r.plan not in ["","rock","machine","exp"]: return false
	if typeof(r.act) not in [TYPE_INT,TYPE_FLOAT] or r.act<2 or r.act>5 or r.act!=int(r.act) or not s.flags.has_all(cfg.gear+["joined","together"]): return false
	if r.leg=="LEG43" and not r.path: return false
	if s.node=="CONTACT" and not events.data.has(r.get("return_event","")): return false
	if s.node=="SUMMARY" and (not r.ending is String or not r.ending or not book.has("END-"+r.ending)): return false
	if not r.traits is Dictionary or not r.traits.has_all(cfg.traits) or not r.done is Dictionary: return false
	if not r.queue is Array or not r.counts is Array or r.counts.size()!=3 or not r.offers is Array: return false
	if s.node=="CROSS" and (r.mode not in ["FLAPPY","SHOOTING"] or r.queue.is_empty()): return false
	if r.leg!="" and not cfg.legs.has(r.leg): return false
	if cfg.legs.has(s.node) and (r.leg!=s.node or r.offers.is_empty() or r.step>=steps(r)): return false
	for entry in r.offers:
		if not entry is Dictionary or not events.data.has(entry.get("event")) or entry.get("flight") not in ["","FLAPPY","SHOOTING"] or not entry.get("cost") in [1.0,2.0,3.0,1,2,3]: return false
	for id in r.queue:
		if not events.data.has(id): return false
	if s.has("planet") and s.planet not in [0,1,2,0.0,1.0,2.0]: return false
	if s.has("fuel") and (typeof(s.fuel) not in [TYPE_FLOAT,TYPE_INT] or s.fuel<0 or s.fuel>cfg.capacity): return false
	return true

func event_id(act,n):
	return "%d막-S%02d"%[act,n]

func steps(r):
	var leg=cfg.legs[r.leg]
	if leg.has("paths"): return leg.paths[r.path].size()
	return leg.sizes.size()

func candidates(s):
	var r=s.run
	var leg=cfg.legs[r.leg]
	if leg.has("paths"): return [event_id(4,leg.paths[r.path][r.step])]
	var pool=[]
	var priority=[]
	# Give unresolved links and alternate sources of records the earliest slots.
	var needed=[]
	var m=r.marks
	if r.act==2:
		if m.has("beacon"): needed.append(14)
		if r.step==0: needed.append_array([16,10,25,27,8])
		if r.step==1: needed.append_array([11,21,12,2,29])
	elif r.act==3:
		if r.done.has("2막-S25"): needed.append(53)
		if m.has("R_FIRST") or r.done.has("2막-S10"): needed.append(58)
		if m.has("M_BASE") and not m.has("M_TECH"): needed.append(48)
		if m.has("X_SAMPLE") and not m.has("X_TRACK"): needed.append(42)
		if m.has("T_CLUE") and not m.has("T_ANALYSIS"): needed.append(61)
		if m.has("D_EARLY") and not m.has("D_SIGNAL"): needed.append(51)
	elif r.leg=="LEG42" and m.has("X_TRACK"): needed.append(68)
	for id in voyage.events:
		if not id.begins_with(str(int(r.act))+"막-") or r.done.has(id) or id in r.queue: continue
		var n=int(id.right(2))
		if leg.has("pool") and not float(n) in leg.pool: continue
		if id in cfg.held: continue
		if r.act==3 and s.flags.stabilizer and n in [35,40]: continue
		if r.act==2 and n==14 and not r.done.has("2막-S08"): continue
		if r.act==3 and n==53 and not r.done.has("2막-S25"): continue
		if n in needed: priority.append(id)
		else: pool.append(id)
	priority.shuffle()
	pool.shuffle()
	return priority+pool

func prepare(s):
	var r=s.run
	if r.leg!=s.node:
		r.leg=s.node
		r.step=0
		r.offers=[]
	if not r.offers.is_empty(): return
	var pool=candidates(s)
	var limit=voyage.policy.candidates_by_act["act"+str(int(r.act))]
	if limit==null: limit=voyage.policy.default_candidates
	if not s.flags.compass: limit=1
	if pool.is_empty():
		leave(s)
		return
	limit=mini(limit,pool.size())
	var possible=false
	for i in int(limit):
		var distance=int(voyage.policy.fuel_trial.costs.pick_random())
		var cost=maxi(1,distance-int(s.flags.booster))
		r.offers.append({"cost":cost,"event":pool[i],"flight":cfg.passage.pick_random(),"distance":distance})
		if cost<=s.fuel or (not s.flags.compass and s.fuel>0): possible=true
	if not possible and not s.has("planet"): lose(s,"남은 연료로 갈 수 있는 항로가 없다. 보급할 곳도 남지 않았다.")

func leave(s):
	var r=s.run
	s.node=cfg.legs[r.leg].exit
	r.offers=[]
	if r.leg=="LEG42":
		if r.marks.has("T_CLUE") and r.marks.has("T_ANALYSIS"): r.queue.append("E01")
		if r.marks.has("M_BASE") and r.marks.has("M_TECH"): r.queue.append("E02")
		if r.marks.has("X_TRACE") and r.marks.has("X_TRACK") and r.marks.has("X_SAMPLE"): r.queue.append("E03")
		if not r.queue.is_empty(): start_event(s,r.queue.pop_front())

func start_event(s,id):
	s.node=id
	s.run.phase=""
	s.run.snapshot=s.run.rep
	if id=="4막-S80": s.flags.solar_coords=true

func depart(s,index):
	var r=s.run
	var offer=r.offers[index]
	r.jumps+=1
	s.erase("planet")
	r.offers=[]
	if s.fuel<offer.cost:
		s.fuel=0
		lose(s,"항해 도중 연료가 떨어졌다. 목적지까지 닿지 못했다.")
		return
	s.fuel-=offer.cost
	r.mode=offer.flight
	r.queue=[offer.event]
	if r.leg!="LEG43":
		var amount=int(cfg.legs[r.leg].sizes[r.step])
		var pool=candidates(s)
		r.queue.append_array(pool.slice(0,amount-1))
	r.step+=1
	s.message="항로를 바꿨다.  ·  연료 -%d"%offer.cost
	if r.mode!="": s.node="CROSS"
	else:
		s.message+="  ·  무사히 도착했다."
		arrive(s)

func arrive(s):
	s.planet=voyage.resource_index(randi_range(0,99))
	start_event(s,s.run.queue.pop_front())

func finish_event(s):
	var r=s.run
	var id=s.node
	r.phase=""
	if id=="M4-검문":
		s.node="A4-CHASE"
		return
	if not r.done.has(id):
		r.done[id]=true
		if id!="4막-S71": r.counts[int(r.act)-2]+=1
	if id=="4막-S71":
		s.node="LEG42"
		return
	if r.queue.is_empty() and r.leg=="LEG2" and r.step==steps(r) and r.marks.has("beacon") and not r.done.has("2막-S14"):
		r.queue.append("2막-S14")
	if not r.queue.is_empty(): start_event(s,r.queue.pop_front())
	elif id.begins_with("E"): s.node="A4-04"
	elif r.step>=steps(r): leave(s)
	else: s.node=r.leg

func lose(s,reason):
	s.node="END-bad"
	s.run.loss=reason
	s.run.ending="bad"
	s.run.offers=[]
	s.erase("planet")
	s.message=reason

func ending(s):
	var r=s.run
	var m=r.marks
	if r.loss!="": return "bad"
	if r.plan!="" and r.end_result==r.plan:
		if r.plan=="rock" and m.has_all(["R_FIRST","R_MID","R_COORD"]): return "rock"
		if r.plan=="exp" and m.has_all(["X_SAMPLE","X_TRACK","X_TRACE"]): return "exp"
		if r.plan=="machine" and m.has_all(["M_BASE","M_TECH"]): return "machine"
	var major=events.leaders(r)
	if "이타성" in major and m.has("T_READY") and not m.has("D_PACT"): return "true"
	if "냉혹함" in major and m.has_all(["D_EARLY","D_SIGNAL","D_PACT"]): return "dark"
	return "normal"

func support(r):
	var good=r.traits["이타성"]
	var own=r.traits["자기 보존"]
	if good!=own: return good>own
	for recent in r.recent:
		if recent in ["이타성","자기 보존"]: return recent=="이타성"
	return r.get("reply",0)==0

func options(s):
	var r=s.run
	var id=s.node
	if cfg.legs.has(id):
		var list=[]
		for i in r.offers.size():
			var o=r.offers[i]
			var caption="미확인 항로로 출발    ·    연료 ?"
			if s.flags.compass:
				caption="항로 %d     /     필요 연료 %d"%[i+1,o.cost]
				if o.cost>s.fuel: caption+="     ·     연료 부족"
			list.append({"mode":"","label":caption,"key":"","blocked":o.cost>s.fuel and s.flags.compass or s.fuel==0})
		return list
	if events.data.has(id): return events.options(s)
	match id:
		"A4-04":
			if s.flags.joined: return [{"label":"동료의 뒤를 따라간다","mode":"","key":"","flags":{},"target":"A4-05J"}]
		"CROSS":
			return [{"label":"운석 지대를 통과한다" if r.mode=="FLAPPY" else "차단선을 돌파한다","mode":r.mode,"key":"CROSS-"+r.mode}]
		"CONTACT":
			return [{"label":"식별값을 공유한다","mode":"","key":""},{"label":"송신을 차단한다","mode":"","key":""}]
		"A5-02":
			var action={"rock":"지구를 눈에 담고 성역으로 돌아간다","machine":"기계 행성으로 돌아가 신체 전환을 마친다","exp":"접선 좌표에 정박해 회수선에 오른다"}
			if r.plan in action:
				return [{"label":action[r.plan],"mode":"","key":""}]
	return book[id].options.filter(func(o):return not o.get("preview_only",false))

func resolve(s,index,won):
	var id=s.node
	var r=s.run
	var o=options(s)[index]
	s.message=""
	if cfg.legs.has(id):
		depart(s,index)
	elif events.data.has(id):
		if events.resolve(s,o,won):
			if won and id in ["3막-S42","3막-S43"] and r.marks.has("X_SAMPLE") and not r.marks.has("X_TRACK"):
				r.return_event=id
				s.node="CONTACT"
			else: finish_event(s)
		elif r.phase=="fallback": won=false
	elif id=="CONTACT":
		if index==0: r.marks.X_TRACK=true
		s.message="식별값을 보냈다." if index==0 else "기록 공유를 거부했다."
		s.node=r.return_event
		finish_event(s)
	elif id=="CROSS":
		if won:
			s.message="통과에 성공했다."
			arrive(s)
		else: lose(s,"항해 중 기체를 잃었다. 다음 행성에 도착하지 못했다.")
	elif id=="A5-02":
		r.end_result=r.plan
		r.ending=ending(s)
		s.node="END-"+r.ending
	else:
		s.node=o.target
		events.score(r,o.get("trait",""))
		if won:
			s.flags.merge(o.flags,true)
			s.message=o.get("success","")
		elif o.has("on_loss"):
			s.node=o.on_loss
			s.message="조사를 끝내지 못했다. 항구로 돌아왔다."
		else: lose(s,"탈출에 실패했다. 마지막 응답은 여기서 끊겼다.")
		r.resolved.append(id)
		if won:
			match id:
				"A2-03":
					r.reply=index
					s.fuel=int(o.supply)
					r.rep+=[1,0,-1][index]
					s.message+="  ·  연료 %d"%s.fuel
				"A2-05": r.act=3
				"A3-06","A3-06b":
					s.fuel=mini(s.fuel+2,cfg.capacity)
					s.erase("planet")
				"A3-09": r.act=4
				"A4-02": r.hid=index==1
				"A4-03": start_event(s,"4막-S71")
				"A4-04":
					if s.flags.joined:
						s.node="A4-05J"
						s.flags.together=false
					else: r.path="C"
				"A4-05R": start_event(s,"M4-검문")
				"A4-CHASE":
					for k in cfg.gear:
						if s.flags[k]:
							r.locked[k]=true
							s.flags[k]=false
				"A4-06R":
					s.flags.merge(r.locked,true)
					r.locked={}
					s.message="비상 회로에 항해 장치를 다시 연결했다."
				"A4-07":
					r.path="A" if support(r) else "B"
					s.node="A4-08J-R" if r.path=="A" else "A4-08N-F"
				"A4-11":
					if r.path=="": r.path="A" if s.flags.get("solar_coords",false) else "B"
				"A4-12":
					s.erase("planet")
					r.act=5
	if cfg.legs.has(s.node): prepare(s)
	var record=s.message
	if id.begins_with("END-"): record=book[id].title
	if id=="A5-02": record=book[s.node].title
	if not won and record=="": record="실패"
	s.log.append({"node":id,"choice":o.label,"key":o.key,"success":won,"result":record,"traits":events.leaders(r)})

func summary(s):
	var r=s.run
	var major=events.leaders(r)
	var feeling={"이타성":"먼저 손을 내민 순간들이 떠오른다.","자기 보존":"다음 날까지 살아남는 일이 가장 중요했다.","탐구심":"이해하지 못한 것들에 자꾸 눈이 갔다.","자주성":"마지막까지 내 길은 내가 정했다.","냉혹함":"돌아갈 수 있다면 대가는 감수할 생각이었다."}
	var text="아직 이 항해에 대해 할 말이 없다."
	if major: text=feeling[major[0]]
	return "%s\n항해 %d회   ·   행성 탐험 %d회   ·   사건 %d / %d / %d   ·   평판 %+d"%[text,r.jumps,r.visits,r.counts[0],r.counts[1],r.counts[2],r.rep]

func present(s):
	var r=s.run
	var id=s.node
	var scene=book[id].duplicate(false)
	scene.icon=scene.get("icon","signal")
	if events.data.has(id):
		scene.body=events.context(s)
		if id.begins_with("4막-S7"): scene.icon="swarm"
	elif cfg.legs.has(id):
		var leg=cfg.legs[id]
		var phrase=leg.beats[r.step] if leg.has("beats") else "창 너머로 이동 가능한 항로가 보인다."
		var info="나침반에 표시된 숫자는 항로별 필요 연료다." if s.flags.compass else "나침반이 없다. 도착하기 전까지 필요한 연료를 알 수 없다."
		if s.fuel==0 or (s.flags.compass and options(s).all(func(o):return o.blocked)):
			info="연료가 부족하다. 출발하기 전에 행성을 탐험할 수 있다."
		scene.body=phrase+"\n"+info
		scene.title="%s   ·   %d / %d"%[leg.group,r.step+1,steps(r)]
	elif id=="CROSS":
		scene.body="전방에 파편이 밀려온다. 사이를 통과해야 한다." if r.mode=="FLAPPY" else "무인 포대가 항로를 막았다. 길을 열어야 한다."
		scene.body+="\n기본 항해 중 기체를 잃으면 이번 여행이 끝납니다."
	elif id=="SUMMARY":
		scene.title=book["END-"+r.ending].title
		scene.body=summary(s)
	elif s.flags.joined and scene.has("joined"): scene.body=scene.joined
	if id=="A4-11" and r.get("hid",false): scene.body+="\n잔해 속에 숨었던 그날도 나를 그냥 지나쳤던 걸까?"
	if id=="A5-02" and r.plan!="": scene.body="눈앞에 지구가 있다. 약속한 장소로 향할 시간이다."
	if id in ["A4-08J-R","A4-08J-F","A4-08N-F","A4-09","A4-06R","A4-CHASE","A2-03","A4-02"]:
		scene.body+="\n탈출 또는 생존 실패 시 여행이 끝납니다."
	return scene
