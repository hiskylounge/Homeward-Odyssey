extends RefCounted
# V9 row execution. An encounter can contain several choices but settles only once.
var data={}
var config
var observed={}
const Memory=preload("res://campaign/memory.gd")

func setup(source,book,voyage,cfg):
	config=cfg
	data=voyage.events.duplicate(true)
	var ref=source.read("sub/reference")
	for row in ref.records:
		if row.key.ends_with(" / 관찰"): observed[row.key.get_slice(" / ",0)]=row.text1
	for row in ref.choices:
		if row.id=="M2-03": continue
		if not data.has(row.id):
			data[row.id]={"title":row.title,"body":row.title,"options":[]}
		data[row.id].options.append(row)
	for id in data:
		var e=data[id]
		if not book.has(id):
			book[id]={"title":e.title,"body":e.body,"options":[]}
		for o in e.options:
			if o.mode not in ["선택","협상","RUN","FLAPPY","SHOOTING"]:
				source.error="알 수 없는 행동 "+o.key
	data["E01"].body="기록해 둔 신호와 표본실 자료를 포개니 지시가 끊기는 짧은 틈이 보인다. 지구에 접근할 때 쓸 차단 순서를 만들 수 있다."
	data["E02"].body="“기억을 옮길 몸을 준비할까요?” 병동에서 도면과 내 이름이 적힌 예약표가 왔다. 먼저 지구를 확인할 시간은 있다고 한다."
	data["E03"].body="“식별값이 일치합니다. 지구 근처에 회수선을 보내겠습니다.” 승선 조건은 내 몸을 연구용으로 제공하는 것이다."
	data["M4-검문"].body="기록에 뜬 두 번호가 같다. “소유자를 어디에 두고 왔습니까?” 어떤 답을 하든 심사 중에는 배를 돌려받지 못한다."
	for key in data:
		book[key].title=data[key].title.split(" (")[0].replace(" ★","")
		if key=="3막-S40": book[key].title="잡음 차단 벙커"
		if voyage.events.has(key) and (not data[key].get("thought","") or not data[key].body):
			source.error="사건 본문 또는 회고 누락 "+key
			return

# A later stage replaces the original question, including after a reload.
func context(s):
	var id=s.node
	var r=s.run
	if r.phase=="post": return data[id].post
	if r.phase=="fallback": return "도시가 내 지난 행적을 들며 교섭을 거절했다. 포문이 다시 열린다. 피난민을 엄호할지, 도시의 포격을 도울지 정해야 한다."
	var t=data[id].body
	var together=s.flags.together
	if id=="3막-S43":
		t=("동료가 잡혔다. " if together else "내 배를 살피던 현지 정비공이 잡혔다. ")+t
	if id=="4막-S66": t+=" "+("동료가 나간 쪽이다." if together else "피난선이 사정권에 들었다.")
	if id=="4막-S75": t+=" "+("손이 동료의 코어 쪽으로 뻗는다." if together else "손이 기수를 민간선 쪽으로 꺾는다.")
	if id=="4막-S71" and r.marks.has("research"): t+=" 해부 기록실의 일련번호다."
	if id=="4막-S73":
		t+="\n"+("보조 박동이 표본실의 파형과 같다. 내 몸은 포식체의 몸이다." if r.path=="B" else "흡수한 기억 특유의 파형이다. 내 가족의 기억은 사진 속 아버지에게서 왔다.")
	if id=="4막-S72" and Memory.chose(s,"3막-S51 / 기본 2"): t+=" 일지에 적은 간격이다."
	if id=="4막-S84" and r.marks.has("saved_ark"): t+=" 방주에서 구한 이들의 목소리다."
	if id=="3막-S53" and r.done.has("2막-S25"):
		if Memory.chose(s,"2막-S25 / 기본 1"): t+=" 물에 뜨는 법만 남았던 그가 생각난다."
		elif Memory.chose(s,"2막-S25 / 기본 2"): t+=" 그때도 기억을 지우는 건 거절했다."
	if id=="3막-S58" and r.done.has("2막-S10"):
		t+=" 저번에 부순 것과 같은 드릴이다." if Memory.chose(s,"2막-S10 / 기본 1") else "산맥에서 듣던 비명이다."
	if id in ["4막-S72","4막-S76","3막-S37","3막-S51"] and s.flags.stabilizer:
		t+=" 안정 장치가 잡음만 걷어 낸다."
	if id in ["2막-S05","2막-S13","3막-S58"]:
		t+=" 번역기가 켜진다." if s.flags.translator else "말뜻은 알 수 없다."
	if id in ["E03","4막-S84"] and r.plan and (id=="E03" or r.marks.has("R_MID")):
		t+="\n새 약속을 하면 "+("병동 예약을" if r.plan=="machine" else "회수선 접선을")+" 취소해야 한다."
	return t

func allowed(s,o):
	var r=s.run
	var id=s.node
	var c=o.choice
	if o.companion=="동행 중" and not s.flags.together: return false
	if o.companion=="미합류" and s.flags.joined: return false
	if c.begins_with("ML") and not s.flags.get("translator",false): return false
	if c in ["X08-01","X09-01"] and r.snapshot<4: return false
	if c=="X15-01" and not r.done.has("2막-S10"): return false
	if r.phase=="fallback": return c.begins_with("기본")
	if id=="2막-S03": return (c=="접근")==(r.phase=="")
	var post=false
	for prefix in ["EX05","ML01","ML03","X01-","X02-","X04-","X05-","X07-","X10-","X13-","X16-"]:
		if c.begins_with(prefix): post=true
	return post==(r.phase=="post")

func options(s):
	var result=[]
	for o in data[s.node].options:
		if not allowed(s,o): continue
		var item=o.duplicate()
		if item.mode in ["선택","협상"]: item.mode=""
		if item.choice.begins_with("ML"): item.hint="번역기 대응"
		if item.choice=="EX04-1" and not s.run.marks.has("R_MID"): continue
		if item.key in ["2막-S21 / 기본 1","2막-S22 / 기본 1","3막-S50 / 기본 1","3막-S55 / 기본 1","3막-S57 / 기본 1"]:
			item.blocked=s.fuel<1
			item.label+="    ·    연료 1"
		var fuel=config.fuel.get(item.key,[0,0])
		if fuel[1]<0: item.risk="실패 시 연료 최대 %d칸 소모"%(-fuel[1])
		elif fuel[0]<0 and not item.has("blocked"): item.risk="성공 시 연료 최대 %d칸 소모"%(-fuel[0])
		if item.get("blocked",false): item.label+=" 부족"
		result.append(item)
	if result.is_empty():
		result.append({"choice":"관찰","key":s.node+" / 관찰","label":"일지에 남기고 떠난다","mode":"","log_success":observed.get(s.node,"주변을 살피고 떠났다.")})
	return result

func follow(s,c):
	match s.node:
		"2막-S03": return c=="접근"
		"2막-S02","2막-S07","2막-S08","4막-S70","4막-S79": return c=="기본 1"
		"2막-S05","3막-S58": return c=="기본 1" and s.flags.get("translator",false)
		"2막-S14": return c=="기본 1" and s.run.marks.has("beacon")
		"3막-S48","3막-S53": return c.begins_with("기본")
		"3막-S57": return c=="기본 1" and s.run.snapshot<=-4
	return false

func score(r,quality):
	if quality not in config.traits: return
	r.traits[quality]+=1
	r.recent.erase(quality)
	r.recent.push_front(quality)

func leaders(r):
	var total=0
	for value in r.traits.values(): total+=value
	if total==0: return []
	var order=r.recent.duplicate()
	order.sort_custom(func(a,b):return r.traits[a]>r.traits[b] or (r.traits[a]==r.traits[b] and r.recent.find(a)<r.recent.find(b)))
	if order.size()==1 or (r.traits[order[0]]-r.traits[order[1]])*100>=15*total: return [order[0]]
	return order.slice(0,2)

func impact(s,o):
	var r=s.run
	var m=r.marks
	var c=o.choice
	var first=c=="기본 1"
	var second=c=="기본 2"
	if o.get("success","").contains("기능 1개"):
		for i in config.gear.size():
			if not s.flags.get(config.gear[i],false):
				s.flags[config.gear[i]]=true
				s.message+="  ·  "+config.gear_names[i]+" 획득"
				break
	match s.node:
		"2막-S08":
			if first: m.beacon=true
		"2막-S16","2막-S29": m.T_CLUE=true
		"2막-S28":
			if c=="기본 3": m.T_CLUE=true
		"2막-S10","2막-S11","2막-S13":
			if first or c=="ML02-3": m.R_FIRST=true
			if c=="X03-01" or (second and s.node!="2막-S10"): m.D_EARLY=true
		"2막-S21":
			if second: m.D_EARLY=true
		"2막-S02","2막-S27":
			if c=="EX05-1" or (s.node=="2막-S27" and second): m.X_SAMPLE=true
		"2막-S12","2막-S25":
			if first: m.M_BASE=true
		"3막-S40":
			if first: m.T_ANALYSIS=true
		"3막-S41":
			if second:
				m.T_ANALYSIS=true
				m.research=true
		"3막-S61": m.T_ANALYSIS=true
		"3막-S37","3막-S51":
			if s.node=="3막-S51": m.pulse=true
			if second:
				if s.node=="3막-S37": m.T_ANALYSIS=true
				if m.has("D_EARLY"): m.D_SIGNAL=true
		"3막-S48","3막-S54":
			if (s.node=="3막-S48" and c=="기본 3") or (s.node=="3막-S54" and second): m.M_TECH=true
		"3막-S58":
			if m.has("R_FIRST") and first: m.R_MID=true
		"4막-S68":
			if second and m.has("X_TRACK"): m.X_TRACE=true
		"4막-S70":
			if first: m.saved_ark=true
		"4막-S76":
			if c=="기본 3": m.D_PACT=true
		"4막-S84":
			if m.has("R_MID"):
				m.R_COORD=true
				if c=="EX04-1":
					r.plan="rock"
					s.message="지구를 확인한 뒤 이 배로 성역에 돌아오겠다고 약속했다."
		"E01":
			if c=="E01-1": m.T_READY=true
		"E02","E03":
			if c.ends_with("-1"):
				r.plan="machine" if s.node=="E02" else "exp"
				s.message="지구를 본 뒤 병동으로 돌아와 몸을 옮기기로 했다." if r.plan=="machine" else "내 신원을 보냈다. 지구 근처에서 회수선과 만나기로 했다."

# Returns true only after the complete choice chain.
func resolve(s,o,won):
	var r=s.run
	var choice=o.choice
	score(r,o.get("trait",""))
	s.message=o.get("log_success" if won else "log_failure","")
	if s.message in ["","—"]: s.message="기록을 남겼다." if won else "교신이 끊겼다."
	if o.get("pending",false) and r.phase!="fallback":
		if r.snapshot<0:
			r.phase="fallback"
			s.message=o.log_failure
			return false
	var delta=config.fuel.get(o.key,[0,0])[0 if won else 1]
	if delta:
		var before=s.fuel
		s.fuel=clampi(s.fuel+delta,0,config.capacity)
		s.message+="  ·  연료 %d → %d (%+d)"%[before,s.fuel,s.fuel-before]
		if before+delta>config.capacity: s.message+="  ·  초과 %d"%(before+delta-config.capacity)
	if won:
		var prior_plan=r.plan
		r.rep+=2 if choice=="ML02-3" else int(o.get("reputation_proposal","0"))
		impact(s,o)
		if prior_plan and prior_plan!=r.plan: s.message+="  ·  이전 약속을 취소했다."
		if r.phase=="" and follow(s,choice):
			r.phase="post"
			return false
	return true
