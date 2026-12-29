extends RefCounted
# V9 row execution. An encounter can contain several choices but settles only once.
var data={}
var config
var observed={}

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
	data["E01"].body="수신한 파형과 연구 기록이 맞아떨어진다. 모체가 보내는 지시를 차단할 수 있을 것 같다."
	data["E02"].body="기계 병동에서 내 기억을 옮길 빈 몸을 준비할 수 있다는 답신이 왔다."
	data["E03"].body="검문 때 남긴 식별값을 확인한 회수선이 접선을 제안한다. 나를 연구 대상으로 삼을 생각이다."
	data["4막-S71"].body="수조의 생체 파형이 내 손끝에서 측정된 파형과 겹친다. 실험실의 마지막 단말이 아직 작동한다."
	data["4막-S72"].body="피난선이 가까워질수록 두 번째 심장이 빠르게 뛴다. 표본실의 포식체 파형과 정확히 겹친다."
	data["4막-S84"].body="돌과 돌 사이로 신호가 번진다. “우리는 네 허기의 대상이 아니다. 여기서 함께 살 수도 있다.”"
	data["4막-S79"].body="정찰선에서 구조 요청이 온다. 포화 너머로 정체를 알 수 없는 파동이 번진다."
	data["3막-S43"].body="갱단이 인질의 위치를 보내왔다. 고철을 쌓아 올린 요새가 도킹 통로를 가로막고 있다."
	data["4막-S66"].body="정화기가 협곡으로 들어왔다. 수신기에는 경고음만 울린다."
	data["4막-S68"].body="기계 연합이 외곽의 피난 통로를 봉쇄했다. 초소 뒤편으로 방어 포탑이 고개를 든다."
	data["4막-S75"].body="팔이 내 의지와 다르게 움직인다. 손가락이 조종간을 움켜쥔다."
	data["4막-S80"].body="미끼에 복사된 인류 탐사선의 원래 항적을 발견했다. 태양계 좌표를 먼저 저장했다."
	for key in data:
		var title=data[key].title.split(" (")[0].replace(" ★","")
		book[key].title=title

func context(s):
	var id=s.node
	var state=s.run
	var t=observed.get(id,config.lines.get(id,data[id].body))
	if id=="M4-검문": return "실종된 기계의 이름이 붉게 깜빡인다. “마지막으로 본 곳이 어디입니까?”"
	if id=="2막-S03" and state.phase=="post": t="전력선 끝에서 희미한 목소리가 들렸다. “이제 전원을 끊어 줘.”"
	if id=="3막-S43": t+="\n"+("동료가 묶여 있다." if s.flags.together else "내 배를 손봐 준 정비공이 묶여 있다.")
	if id=="4막-S75": t+="\n"+("동료의 코어 쪽으로 팔이 뻗는다." if s.flags.together else "민간선을 향해 기수가 돌아간다.")
	if id=="4막-S71" and state.marks.has("research"): t+="\n해부 기록실에서 회수한 자료와 같은 일련번호다."
	if id=="4막-S73":
		t="무장을 끝낸 복수귀가 측정값을 보냈다. "
		t+="파형이 표본실 기록과 맞아떨어진다. 내 몸은 포식자의 것이었다." if state.path=="B" else "기억은 먹힌 뒤에도 남았다. 내 안에 있는 건 사진 속 남자의 기억이었다."
	if id=="4막-S63": t="아이를 안아 올린 날을 기억한다. 그런데 그날 거기 있던 사람과 이곳까지 온 나는 서로 다르다.\n조종간을 쥔 손이 떨린다."
	if id=="4막-S72" and state.marks.has("pulse"): t+="\n항해 일지에 적어 둔 두 박동의 간격과 같다."
	if id=="4막-S84" and state.marks.has("saved_ark"): t+="\n방주에서 구조했던 이들이 내 신호를 알아봤다."
	if id=="3막-S53" and state.done.has("2막-S25"): t+="\n기억 제한 구역에서 내렸던 판단이 떠오른다."
	if id in ["4막-S72","4막-S76","3막-S37","3막-S51"] and s.flags.get("stabilizer",false): t+="\n정신 안정 장치가 잡음을 줄인다. 그 아래서 같은 파형이 계속된다."
	if id in ["2막-S05","2막-S13","3막-S58"]: t+="\n"+("번역기가 대화의 뜻을 짚어 낸다." if s.flags.get("translator",false) else "소리는 들리지만 뜻을 알아들을 수 없다.")
	if state.phase=="post" and id in ["2막-S07","2막-S08","2막-S14","4막-S70","4막-S79"]: t="위기를 넘긴 이들이 내게 다음 행동을 묻는다."
	if state.phase=="fallback": t="응답이 끊겼다. 다른 방법을 골라야 한다."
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
		if item.choice=="E02-1": item.label="태양계 확인 후 기계 신체로 전환하기로 합의한다"
		if item.choice=="E03-1": item.label="회수선에 신원을 보내고 접선에 동의한다"
		if item.choice=="EX04-1" and not s.run.marks.has("R_MID"): continue
		if item.key in ["2막-S21 / 기본 1","2막-S22 / 기본 1","3막-S50 / 기본 1","3막-S55 / 기본 1","3막-S57 / 기본 1"]:
			item.blocked=s.fuel<1
			item.label+="    ·    연료 1"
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
				s.message="전환 절차에 동의했다." if r.plan=="machine" else "회수선과 만날 좌표를 정했다."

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
			s.message="협상이 결렬됐다. 다른 길을 찾아야 한다."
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
