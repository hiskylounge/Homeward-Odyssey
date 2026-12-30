extends RefCounted
const Memory=preload("res://campaign/memory.gd")
const Encounters=preload("res://campaign/encounters.gd")
var events=Encounters.new()
var signals
var cfg
var book
var voyage

func setup(source,stories,nav):
	book=stories
	voyage=nav
	cfg=source.read("navigation/campaign")
	signals=source.read("navigation/signals")
	if source.error: return
	for id in nav.events:
		var cue=signals.get(id)
		if not cue is Dictionary or not cue.get("action") is String or not cue.get("report") is String or not cue.action or not cue.report:
			source.error="수신 신호 누락 "+id
			return
	if not nav.valid_exploration() or not nav.valid_fuel_rules():
		source.error="항해 연료 설정 오류"
		return
	for key in ["act2","act3","act4"]:
		var amount=nav.policy.candidates_by_act.get(key)
		if amount==null: amount=nav.policy.get("default_candidates")
		if typeof(amount) not in [TYPE_FLOAT,TYPE_INT] or amount<1 or amount!=int(amount):
			source.error="항로 후보 수를 확인하세요. "+key
			return
	for key in cfg.legs:
		var leg=cfg.legs[key]
		if leg.has("paths"):
			for path in leg.paths.values():
				for number in path:
					if not nav.events.has(event_id(leg.act,number)):
						source.error="귀환 항로 사건 오류 "+key
						return
			continue
		if typeof(leg.get("trips")) not in [TYPE_INT,TYPE_FLOAT] or leg.trips<1 or leg.trips!=int(leg.trips):
			source.error="자유 여행 횟수 오류 "+key
			return
		if leg.has("pool") and leg.pool.size()<leg.trips:
			source.error="자유 여행 횟수 오류 "+key
			return
		if leg.has("themes") and leg.themes.size()!=ceili(leg.trips/2.0):
			source.error="자유 여행 주제 수 오류 "+key
			return
		if leg.has("beats") and leg.beats.size()!=leg.trips:
			source.error="자유 여행 도입 문장 수 오류 "+key
			return
	book["COMMS"]={"title":"선내 통신함","body":"입항 허가를 기다리는 동안 수신함이 켜졌다. 내가 남긴 기록에 누군가 답을 보내왔다.","memory":"입항을 기다리며 밀린 교신을 열었다.","icon":"signal","options":[]}
	cfg.capacity=nav.policy.fuel_trial.capacity
	events.setup(source,book,nav,cfg)

func initialize(s):
	if s.has("run"): return
	s.run={"act":2,"leg":"","step":0,"jumps":0,"completed":0,"visits":0,"counts":[0,0,0],"done":{},"destination":"",
		"offers":[],"marks":{},"traits":{},"recent":[],"rep":0,"snapshot":0,"phase":"","plan":"","path":"",
		"resolved":[],"ending":"","loss":"","mode":"","end_result":"","locked":{}}
	for name in cfg.traits: s.run.traits[name]=0
	for system in cfg.gear:
		if not s.flags.has(system): s.flags[system]=false
	s.flags.merge({"joined":false,"together":false})
	if s.node=="A2-04" and not s.has("fuel"):
		s.fuel=5 if not s.flags.joined else 4 if s.flags.get("extra_fuel",false) else 3

# Older checkpoints counted departures immediately and queued several stories.
# Keep the paid route / active choice, not the unplayed stories after it.
func upgrade_trip(s):
	var r=s.run
	if not r is Dictionary: return false
	if not r.has("queue"): return true
	if not r.queue is Array or not r.get("done") is Dictionary or not r.get("counts") is Array or r.counts.size()!=3: return false
	if typeof(r.get("step")) not in [TYPE_INT,TYPE_FLOAT] or typeof(r.get("jumps")) not in [TYPE_INT,TYPE_FLOAT]: return false
	var current=""
	if s.node=="CROSS":
		if r.queue.is_empty(): return false
		current=r.queue.front()
	elif s.node=="CONTACT": current=r.get("return_event","")
	elif voyage.events.has(s.node) and s.node!="4막-S71": current=s.node
	r.destination=current
	r.completed=r.jumps
	if current!="":
		r.step-=1
		r.completed-=1
	elif r.get("ending")=="bad":
		# A failed crossing or drift had a departure, but no arrival.
		for i in range(s.log.size()-1,-1,-1):
			var origin=s.log[i].get("node","")
			if origin.begins_with("END-") or origin=="SUMMARY": continue
			if origin=="CROSS" or cfg.legs.has(origin): r.completed=maxi(0,r.completed-1)
			break
	# Separate ship transmissions from historical planet encounters as well.
	for id in ["E01","E02","E03"]:
		if r.done.has(id): r.counts[2]=maxi(0,r.counts[2]-1)
	r.erase("queue")
	return true

func valid(s):
	var r=s.run
	if not r is Dictionary or not r.has_all(["act","leg","step","offers","done","destination","completed","marks","traits","counts","ending","locked","phase","recent","path","jumps","visits","snapshot","mode","plan","resolved","loss","end_result","rep"]): return false
	if not r.recent is Array or not r.marks is Dictionary or not r.locked is Dictionary or not r.resolved is Array: return false
	if typeof(r.step) not in [TYPE_INT,TYPE_FLOAT] or r.step!=int(r.step) or r.step<0: return false
	if r.path not in ["","A","B","C"] or r.plan not in ["","rock","machine","exp"]: return false
	if typeof(r.act) not in [TYPE_INT,TYPE_FLOAT] or r.act<2 or r.act>5 or r.act!=int(r.act) or not s.flags.has_all(cfg.gear+["joined","together"]): return false
	if r.leg=="LEG43" and not r.path: return false
	if s.node=="CONTACT" and not events.data.has(r.get("return_event","")): return false
	if s.node=="SUMMARY" and (not r.ending is String or not r.ending or not book.has("END-"+r.ending)): return false
	if not r.traits is Dictionary or not r.traits.has_all(cfg.traits) or not r.done is Dictionary: return false
	if not r.destination is String or not r.counts is Array or r.counts.size()!=3 or not r.offers is Array: return false
	if typeof(r.jumps) not in [TYPE_FLOAT,TYPE_INT] or r.jumps<0 or r.jumps!=int(r.jumps): return false
	if typeof(r.completed) not in [TYPE_INT,TYPE_FLOAT] or r.completed<0 or r.completed!=int(r.completed) or r.completed>r.jumps: return false
	if s.node=="CROSS" and r.mode not in ["FLAPPY","SHOOTING"]: return false
	if s.node=="COMMS" and transmissions(r).is_empty(): return false
	if r.leg!="" and not cfg.legs.has(r.leg): return false
	if cfg.legs.has(s.node) and (r.leg!=s.node or r.offers.is_empty() or r.step>=steps(r)): return false
	for entry in r.offers:
		if not entry is Dictionary or not voyage.events.has(entry.get("event")) or r.done.has(entry.event): return false
		if entry.get("flight") not in ["","FLAPPY","SHOOTING"] or entry.get("cost") not in [1.0,2.0,3.0,1,2,3]: return false
	var in_trip=s.node in ["CROSS","CONTACT"] or (voyage.events.has(s.node) and s.node!="4막-S71")
	if in_trip:
		if r.leg=="" or r.step>=steps(r) or not voyage.events.has(r.destination) or r.done.has(r.destination): return false
		if s.node!="CROSS" and r.destination!=(r.return_event if s.node=="CONTACT" else s.node): return false
	elif r.destination!="": return false
	if s.has("planet") and s.planet not in [0,1,2,0.0,1.0,2.0]: return false
	if s.has("fuel") and (typeof(s.fuel) not in [TYPE_FLOAT,TYPE_INT] or s.fuel<0 or s.fuel>cfg.capacity): return false
	return true

func event_id(act,n):
	return "%d막-S%02d"%[act,n]

func steps(r):
	var leg=cfg.legs[r.leg]
	if leg.has("paths"): return leg.paths[r.path].size()
	return int(leg.trips)

# A follow-up reserves a future trip, never an extra stop at the current planet.
# Reservations are derived from committed history, so reloading cannot consume one.
func reservations(r):
	var direct=[]
	var clues=[]
	var m=r.marks
	if r.leg=="LEG2":
		if m.has("beacon"): direct.append(14)
	elif r.leg in ["LEG31","LEG32"]:
		if r.done.has("2막-S25"): direct.append(53)
		if r.done.has("2막-S10") or m.has("R_FIRST"): direct.append(58)
		if m.has("M_BASE") and not m.has("M_TECH"): clues.append(48)
		if m.has("X_SAMPLE") and not m.has("X_TRACK"): clues.append(42)
		var truth=m.has("T_CLUE") and not m.has("T_ANALYSIS")
		var need_signal=m.has("D_EARLY") and not m.has("D_SIGNAL")
		# S37 can supply both records. Save room for the direct links.
		if truth and need_signal and not r.done.has("3막-S37"): clues.append(37)
		else:
			if truth: clues.append(61)
			if need_signal: clues.append(51)
	elif r.leg=="LEG42" and m.has("X_TRACK"):
		direct.append(68)
	return [direct,clues]

func candidates(s):
	var r=s.run
	var leg=cfg.legs[r.leg]
	if leg.has("paths"): return [event_id(4,leg.paths[r.path][r.step])]
	var remaining=steps(r)-int(r.step)
	if r.leg=="LEG31": remaining+=int(cfg.legs.LEG32.trips)
	var reserved=reservations(r)
	var direct=[]
	var clues=[]
	var pool=[]
	var theme=[]
	if leg.has("themes"): theme=leg.themes[floori(r.step/2.0)]
	for id in voyage.events:
		if not id.begins_with(str(int(r.act))+"막-") or r.done.has(id) or id in cfg.held: continue
		var n=int(id.right(2))
		if leg.has("pool") and not float(n) in leg.pool: continue
		if r.act==3 and s.flags.stabilizer and n in [35,40]: continue
		# S08 can open S14. Do not introduce it on the very last departure.
		if r.act==2 and n==8 and remaining<2: continue
		if r.act==2 and n==14 and not r.done.has("2막-S08"): continue
		if r.act==3 and n==53 and not r.done.has("2막-S25"): continue
		if n in reserved[0]: direct.append(id)
		elif n in reserved[1]: clues.append(id)
		else:
			pool.append(id)
			if float(n) in theme: pool.append(id)
	direct.shuffle()
	clues.shuffle()
	if remaining<=direct.size(): return direct
	if remaining<=direct.size()+clues.size(): return direct+clues
	# Two draws' worth of weight for the current theme, still one offer per ID.
	pool.shuffle()
	var ordered=direct+clues
	for id in pool:
		if id not in ordered: ordered.append(id)
	return ordered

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

# These are independent ship communications, not extra planets or travel credits.
func transmissions(r):
	var calls=[]
	if r.marks.has_all(["T_CLUE","T_ANALYSIS"]) and not r.done.has("E01"): calls.append("E01")
	if r.marks.has_all(["M_BASE","M_TECH"]) and not r.done.has("E02"): calls.append("E02")
	if r.marks.has_all(["X_TRACE","X_TRACK","X_SAMPLE"]) and not r.done.has("E03"): calls.append("E03")
	return calls

func leave(s):
	var r=s.run
	s.node=cfg.legs[r.leg].exit
	r.offers=[]
	if r.leg=="LEG42" and not transmissions(r).is_empty(): s.node="COMMS"

func start_event(s,id):
	s.node=id
	s.run.phase=""
	s.run.snapshot=s.run.rep
	if id=="4막-S80": s.flags.solar_coords=true

func depart(s,index):
	var r=s.run
	var offer=r.offers[index]
	var before=s.fuel
	r.jumps+=1
	s.erase("planet")
	r.offers=[]
	if s.fuel<offer.cost:
		s.fuel=0
		lose(s,"항해 도중 연료가 떨어졌다. 목적지까지 닿지 못했다.  ·  필요 %d  /  연료 %d → 0"%[offer.cost,before])
		return
	s.fuel-=offer.cost
	r.mode=offer.flight
	r.destination=offer.event
	s.message="출발  ·  연료 %d → %d  (−%d)"%[before,s.fuel,offer.cost]
	if s.flags.booster: s.message+="  ·  추진기 절감 %d"%(offer.get("distance",offer.cost)-offer.cost)
	if r.mode!="": s.node="CROSS"
	else:
		s.message+="  ·  자동 도착  ·  목적지 사건을 결정하세요."
		arrive(s)

func arrive(s):
	s.planet=voyage.resource_index(randi_range(0,99))
	start_event(s,s.run.destination)

func finish_event(s):
	var r=s.run
	var id=s.node
	r.phase=""
	if id=="M4-검문":
		s.node="A4-CHASE"
		return
	r.done[id]=true
	if id=="4막-S71":
		s.node="LEG42"
		return
	if id.begins_with("E"):
		leave(s)
		return
	# Follow-up choices and the identification exchange reach here only once.
	assert(id==r.destination)
	r.destination=""
	r.step+=1
	r.completed+=1
	r.counts[int(r.act)-2]+=1
	if r.step>=steps(r): leave(s)
	else: s.node=r.leg

func lose(s,reason):
	s.node="END-bad"
	s.run.loss=reason
	s.run.ending="bad"
	s.run.offers=[]
	s.run.destination=""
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
				if o.cost>s.fuel: caption+="     ·     연료 부족 (%d 부족)"%(o.cost-s.fuel)
				else: caption+="     →     도착 잔량 %d"%(s.fuel-o.cost)
			elif not s.fuel: caption+="     ·     연료 없음"
			var choice={"mode":"","label":caption,"key":"","blocked":o.cost>s.fuel and s.flags.compass or s.fuel==0}
			if s.flags.compass:
				# The receiver reports a present observation, never the encounter record or flight roll.
				choice.cost=int(o.cost)
				choice.action=signals[o.event].action
				choice.report=signals[o.event].report
				choice.label+="     ·     "+choice.action
			list.append(choice)
		return list
	if events.data.has(id): return events.options(s)
	match id:
		"COMMS":
			var calls=transmissions(r)
			return [{"label":book[calls[0]].title+"  ·  교신 확인","mode":"","key":""}]
		"A4-04":
			if s.flags.joined: return [{"label":"동료의 뒤를 따라간다","memory":"문을 열어 주던 그를 따라 소독약 냄새가 나는 복도로 들어갔다.","mode":"","key":"","flags":{},"target":"A4-05J"}]
		"CROSS":
			return [{"label":"운석 지대를 통과한다" if r.mode=="FLAPPY" else "차단선을 돌파한다","mode":r.mode,"key":"CROSS-"+r.mode}]
		"CONTACT":
			return [{"label":"추적을 감수하고 식별값을 보낸다","mode":"","key":""},{"label":"송신을 차단한다","mode":"","key":""}]
		"A5-02":
			var action={"rock":"지구를 눈에 담고 성역으로 돌아간다","machine":"기계 행성으로 돌아가 신체 전환을 마친다","exp":"접선 좌표에 정박해 회수선에 오른다"}
			if r.plan in action:
				return [{"label":action[r.plan],"mode":"","key":""}]
	return book[id].options.filter(func(o):return not o.get("preview_only",false))

func resolve(s,index,won):
	var id=s.node
	var r=s.run
	var old_fuel=s.get("fuel",0)
	var completed=r.completed
	var phase=r.phase
	var o=options(s)[index]
	s.message=""
	if cfg.legs.has(id):
		depart(s,index)
	elif id=="COMMS":
		start_event(s,transmissions(r)[0])
	elif events.data.has(id):
		if events.resolve(s,o,won):
			if won and id in ["3막-S42","3막-S43"] and r.marks.has("X_SAMPLE") and not r.marks.has("X_TRACK"):
				r.return_event=id
				s.node="CONTACT"
			else: finish_event(s)
		elif r.phase=="fallback": won=false
	elif id=="CONTACT":
		if index==0: r.marks.X_TRACK=true
		s.message="식별값을 보냈다. 저쪽 화면에도 내 위치가 찍혔다." if index==0 else "요청을 거절하고 송신기를 껐다. 내 식별값은 보내지 않았다."
		s.node=r.return_event
		finish_event(s)
	elif id=="CROSS":
		if won:
			s.message="파편 지대를 빠져나왔다. 끊겼던 신호가 돌아온다." if r.mode=="FLAPPY" else "차단선을 넘었다. 포성 너머로 교신이 잡힌다."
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
			s.message="수레를 놓쳤다. 노인과 더 이야기하지 못하고 항구로 돌아왔다."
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
					if id=="A3-06b": s.message="광장을 뒤로하고 항구에서 연료를 받았다."
					s.message+="  ·  보급 %d → %d  (실제 +%d, 초과 %d)"%[old_fuel,s.fuel,s.fuel-old_fuel,old_fuel+2-s.fuel]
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
					s.message="호송대를 따돌렸다. 압류장에서 항해 장치를 떼어 내고 있다."
					for k in cfg.gear:
						if s.flags[k]:
							r.locked[k]=true
							s.message+="  ·  "+cfg.gear_names[cfg.gear.find(k)]+" 해체"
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
	if not won and o.mode:
		s.message+=("  /  회차 종료" if r.loss else "  /  진행 계속")
	if r.completed>completed: s.message+="  ·  여행 완료 %d회"%r.completed
	if cfg.legs.has(s.node):
		var prior=s.message
		prepare(s)
		if r.loss: s.message=prior+"  /  "+r.loss
	var record=s.message
	if not record and won: record=o.get("memory",book[id].get("memory",""))
	if id.begins_with("END-"): record=book[id].body.replace("\n"," ")
	if id=="A5-02": record=book[s.node].title
	if not won and not record: record="실패"
	var row={"node":id,"choice":o.label,"key":o.key,"success":won,"result":record,"traits":events.leaders(r)}
	Memory.annotate(s,row,o,events.data.get(id,{}),phase)
	if id=="A2-03" and won: row.thought=["이 배에 돌아갈 집이 둘이 됐다.","믿음의 값을 한 칸 더 요구했다.","그가 시설 전력으로 얼마나 버틸지는 모른다."][index]
	if id=="A4-11" and r.get("hid",false): row.thought="그때도 나를 보고 지나친 걸까?"
	if id in ["A2-05","A3-07","A5-02"]: row.thought=Memory.voice(s,["A2-05","A3-07","A5-02"].find(id))
	s.log.append(row)

func summary(s):
	var r=s.run
	var major=events.leaders(r)
	var feeling={"이타성":"먼저 손을 내민 순간들이 떠오른다.","자기 보존":"다음 날까지 살아남는 일이 가장 중요했다.","탐구심":"이해하지 못한 것들에 자꾸 눈이 갔다.","자주성":"마지막까지 내 길은 내가 정했다.","냉혹함":"돌아갈 수 있다면 대가는 감수할 생각이었다."}
	var text="아직 이 항해에 대해 할 말이 없다."
	if major: text=feeling[major[0]]
	return "%s\n항로 출발 %d회   ·   자유 여행 완료 %d회   ·   행성 탐험 %d회\n막별 목적지 사건 %d / %d / %d"%[text,r.jumps,r.completed,r.visits,r.counts[0],r.counts[1],r.counts[2]]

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
		var info="성간 나침반에 잡힌 신호를 따라갈 수 있다." if s.flags.compass else "나침반이 없다. 도착하기 전까지 필요한 연료를 알 수 없다."
		if s.fuel==0 or (s.flags.compass and options(s).all(func(o):return o.blocked)):
			info="연료가 부족하다. 출발하기 전에 행성을 탐험할 수 있다."
		scene.body=phrase+"\n"+info
		scene.title="%s   ·   %d / %d"%[leg.group,r.step+1,steps(r)]
	elif id=="CROSS":
		scene.title="파편 접근" if r.mode=="FLAPPY" else "무인 포대 접근"
		scene.body="전방에 파편이 밀려온다. 사이를 통과해야 한다." if r.mode=="FLAPPY" else "무인 포대가 항로를 막았다. 길을 열어야 한다."
		scene.body+="\n기본 항해 중 기체를 잃으면 이번 여행이 끝납니다."
	elif id=="A4-03":
		scene.body=("잔해에서 빠져나와" if r.get("hid",false) else "포화에서 빠져나와")+" 오래된 시설에 불시착했다. 수조의 표본마다 같은 기록이 붙어 있다."
	elif id=="SUMMARY":
		scene.title=book["END-"+r.ending].title
		scene.body=summary(s)
	elif s.flags.joined and scene.has("joined"): scene.body=scene.joined
	if id=="A4-11" and r.get("hid",false): scene.body+="\n잔해 속에 숨었던 그날도 나를 그냥 지나쳤던 걸까?"
	if id=="A5-02" and r.plan!="": scene.body="눈앞에 지구가 있다. 약속한 장소로 향할 시간이다."
	if id in ["A4-08J-R","A4-08J-F","A4-08N-F","A4-09","A4-06R","A4-CHASE","A2-03","A4-02"]:
		scene.body+="\n탈출 또는 생존 실패 시 여행이 끝납니다."
	return scene
