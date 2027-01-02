extends "res://campaign/voyage17/voyage.gd"
## v0.18 uses the v0.17 cockpit and prologue. No route contains a story preview.
const FILE="res://data/campaign/substories018.json"
const ACT={
	17:"기계가 모은 결정체를 살펴본다",20:"정비공에게 수리를 제안한다",
	32:"대합실을 들여다본다",31:"로봇의 품 안을 살핀다",29:"위성의 음성 기록을 재생한다",
	15:"해적선에 이어진 전력선을 따라간다",21:"조난선의 손상 상태를 확인한다"
}
const CONDITIONS={
	"S07":["A","B"],"S04":["A","C"],"S02":["A"],"S01":["B"],"S15":["A"],"S21":["A","C"]
}
static var stories={}
var story:
	get: return stories[code]
var interlude:
	get: return s.transit in ["echo","ring","resume"]
var is_ring:
	get: return s.ring_active

func _init(key=0,run=""):
	super(key,run)
	if not stories: stories=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not run: run_id="v018-"+run_id.trim_prefix("v17-")
	s.merge({"transit":"","ring_active":false,"interruptions":[],"pending":{},"applied":[],
		"guide":"","ring_misses":0,"answer":-1,"effects":[]})
	s.version=18

func page():
	match phase:
		"gear":
			var p=super()
			p[2][2]="저항기     항해 중 들리는 환청을 줄인다"
			return p
		"signal":
			if story.ways: return approach_page()
			return [CHART[event][0]+"  ·  "+("교신" if s.gear==0 and event in [7,14,20,21] else "관측"),
				story.intro,[ACT[event],"그대로 지나간다"]]
		"approach":
			return approach_page()
		"decision":
			var body=story.reveal.get_slice("] ",1)
			if not story.ways: body=story.setting.get_slice("] ",1)+"\n"+body
			return [story.name,body,story.choices.map(func(c): return c.label)]
		"result":
			return [story.name,story.choices[s.answer].after,["조종실로 돌아간다"]]
		"retry":
			if is_ring:
				var options=["별고리 입구에서 다시 시도한다","속도를 낮춰 통과한다"]
				if s.tries>=2: options.append("고리 바깥쪽으로 우회한다")
				return ["아르고-4  ·  충돌 경보","바위 사이로 이어지는 틈을 따라가자. 짧게 눌러 기체를 띄우고, 손을 떼면 내려간다.",options]
		"port":
			return ["아크-벨 항구","항구의 성도에 처음으로 태양계가 보인다. “변경 관문은 잠겨 있어요. 열쇠를 찾는다면 원형체 연구소에 들러 보세요.”\n연구소로 가려면 잔해 지대 옆을 지나야 한다.",["오르와 잔해 지대 바깥길을 찾는다","항구에서 받은 항로를 그대로 쓴다"]]
	return super()

func approach_page():
	var methods=story.ways.map(func(w): return w.label)
	methods.append("그대로 지나간다")
	return [CHART[event][0]+"  ·  관측",story.intro,methods]

func push(cmd):
	if typeof(cmd)!=TYPE_INT or cmd<0: return false
	if phase=="warp":
		if cmd!=ARRIVE: return false
		match s.transit:
			"echo":
				write("꺼진 수신기","수신기는 꺼져 있었다. 귓속에서 소리가 들렸다가 멎었다." if s.gear!=2 else "저항기 불빛이 켜지자 희미한 울림이 잦아들었다.")
				s.interruptions.append({"leg":s.leg,"kind":"echo","place":event,"damped":s.gear==2})
				s.transit="resume"
			"ring":
				s.ring_active=true
				begin_flight("FLAPPY","별고리에서 빠져나가기")
			"resume":
				s.transit=""
				s.phase="arrival"
			_:
				s.transit={2:"echo",5:"ring"}.get(s.leg,"")
				if not s.transit: s.phase="arrival"
	elif phase=="action" and is_ring:
		if cmd==MISS:
			s.ring_misses+=1
			s.tries+=1
			s.phase="retry"
		elif cmd==CLEAR: exit_ring(false)
		else: return false
	elif phase=="action" and event and cmd==CLEAR:
		s.stages.append(s.mode)
		end_guide()
		s.phase="decision"
	else:
		return super(cmd)
	tape.append(cmd)
	return true

func begin_flight(kind,task):
	start_action(kind,task)
	if kind!="FLAPPY": return
	# A ring flight is neither a storm nor a planet intervention.
	if s.pending.has("S07"): s.guide="S07"
	elif s.pending.has("S01"): s.guide="S01"
	elif event==2 and not is_ring and s.pending.has("S02"): s.guide="S02"

func end_guide():
	if not s.guide: return
	s.applied.append({"source":s.guide,"leg":s.leg,"ring":is_ring})
	s.pending.erase(s.guide)
	s.guide=""

func exit_ring(detour):
	var note="별고리 바깥을 돌아 나왔다." if detour else "암석 사이의 틈으로 빠져나왔다."
	write("별고리",note+" "+CHART[event][0]+" 방면으로 다시 워프했다.")
	s.interruptions.append({"leg":s.leg,"kind":"ring","place":event,"misses":s.ring_misses,
		"detour":detour,"slow":s.slow,"mode":"FLAPPY"})
	end_guide()
	s.ring_active=false
	s.slow=false
	s.tries=0
	s.task=""
	s.mode=""
	s.transit="resume"
	s.phase="warp"

func decide(a):
	match phase:
		"route":
			super(a)
			s.answer=-1
			s.transit=""
		"signal","approach":
			if not story.ways:
				if a==1: complete(-1)
				else:
					s.method=ACT[event]
					s.phase="decision"
			elif a==2: complete(-1)
			else:
				var way=story.ways[a]
				s.method=way.label
				s.approach=a
				var kind={"행성런":"RUN","플래피":"FLAPPY"}.get(way.tag,"")
				if kind: begin_flight(kind,way.label)
				else: s.phase="decision"
		"retry":
			if is_ring:
				if a==2: exit_ring(true)
				else:
					s.slow=a==1
					s.phase="action"
			else:
				super(a)
				if phase=="approach": s.guide=""
		"decision": complete(a)
		"result": next_leg()
		"port":
			write("아크-벨","오르와 잔해 지대 바깥길을 찾았다." if a==0 else "항구에서 받은 항로를 그대로 썼다.")
			route(s.book.back().body)
		_: super(a)

func score(tag):
	for i in TRAITS.size():
		if tag.contains(TRAITS[i]+"+1"): s.v[i]+=1

func complete(answer):
	var result="pass"
	var outcome=CHART[event][0]+"에서 멀어졌다. 그 뒤에 무슨 일이 있었는지는 모른다."
	var picked=""
	s.answer=answer
	if answer>=0:
		result="ABC"[answer]
		var choice=story.choices[answer]
		picked=choice.label
		if s.approach>=0: score(story.ways[s.approach].tag)
		score(choice.tag)
		outcome=choice.after
		s.effects.append({"event":code,"result":result,"effect":choice.tag.get_slice(" / ",1)})
		if result in CONDITIONS.get(code,[]): s.pending[code]=result
		if event==4: s.wave=answer!=1
		if event==7: s.cargo=result
		write(CHART[event][0],choice.log)
	else:
		s.method="지나간다"
		write(CHART[event][0],outcome)
	s.history.append({"leg":s.leg,"event":code,"place":event,"method":s.method,"result":result,
		"choice":picked,"modes":s.stages.duplicate(),"v":s.v.duplicate(),"body":outcome})
	s.news=""
	s.visits+=1
	s.mode=""
	if answer>=0: s.phase="result"
	else: next_leg()

func next_leg():
	match s.visits:
		2: s.phase="chair"
		4: s.phase="port"
		6: s.phase="lab"
		_: route(CHART[event][0]+" 궤도를 떠났다. 다음 행성을 고르자." if s.answer>=0 else s.history.back().body)
