extends RefCounted
## The deck leads to a destination, never directly to an action scene.
const Places=preload("res://campaign/voyage17/places.gd")
const CHART=Places.CHART
const ACTIONS=Places.ACTIONS
const GEAR=["번역기","나침반","저항기"]
const TRAITS=["연대","결단","경계","직시","자아"]
const ARRIVE=10
const RECEIVE=11
const CLEAR=12
const MISS=13
const WARP_SECONDS=1.85
const ARRIVAL_SECONDS=1.2
static var data={}
var seed_value:int
var run_id:String
var s:Dictionary
var tape=[]
var phase:
	get: return s.phase
var id:
	get: return "%02d"%s.leg if s.leg else "P"
var event:
	get: return s.place
var code:
	get: return "S%02d"%event
var offers:
	get: return s.chart[s.leg-1] if phase=="route" else []
var mode:
	get: return s.mode if phase=="action" else ""
var at_window:
	get: return phase in ["warp","arrival"]
var aids:
	get: return s.gear==2 and event in [2,14,9]
var support:
	get: return s.cargo in ["A","B"]

func _init(key=0,run=""):
	if not data: data=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/voyage18.json")).events
	seed_value=key
	run_id=run if run else "v17-%d-%06d"%[Time.get_unix_time_from_system(),randi()%1000000]
	var rng=RandomNumberGenerator.new()
	rng.seed=key
	var chart=[]
	for pool in Places.POOLS:
		var ids=pool.duplicate()
		var left=ids.pop_at(rng.randi_range(0,ids.size()-1))
		chart.append([left,ids[rng.randi_range(0,ids.size()-1)]])
	s={"phase":"intro","place":0,"previous":0,"leg":0,"visits":0,"gear":-1,"chart":chart,
		"bond":0,"v":[0,0,0,0,0],"W":false,"knocks":0,"mode":"","task":"","approach":-1,"tries":0,
		"slow":false,"stages":[],"method":"","cargo":"","wave":false,"assisted":false,
		"history":[],"book":[],"news":"","version":17}
	write("멎은 시계","다시 돌아가겠다고 약속했다. 얼굴들이 담긴 시계를 주머니에 넣었다.")

func write(title,body):
	s.book.append({"leg":s.leg,"title":title,"body":body})

func page():
	# Speaker, line, choices. Planet names and descriptions are the only route content.
	match phase:
		"intro": return ["불시착 지점","바이저에 금이 갔다. 왼쪽 쇄골이 욱신거린다. 발치에 떨어진 시계를 열자 식탁에 둘러앉은 얼굴들이 보인다. 돌아가겠다고 약속했는데.\n아르고-4의 무너진 격벽 너머에서 금속 소리가 난다.",["시계를 챙겨 잔해 너머로 달린다"]]
		"knock": return ["격벽 너머","잠시 뒤 안쪽에서 한 번, 스패너 두드리는 소리가 돌아왔다." if s.knocks else "틈 사이로 기계 팔 하나가 보인다. “살아 있으면 두 번 두드려.” 내가 먼저 신호를 보내 보기로 했다.",["한 번 더 두드린다" if s.knocks else "격벽을 두드린다"]]
		"rescue": return ["정비 기계 오르","똑, 똑. 이번에는 두 번이다. 문을 밀자 낡은 정비 기계가 비틀거리며 일어선다. 어깨가 꺾였다. 우리 머리 위에서 모래가 쏟아진다.",["오르의 어깨를 받쳐 함께 나간다","먼저 출구를 확보하고 오르를 이끈다"]]
		"gear": return ["아르고-4  ·  조종실","오르가 고친 성도에 지구가 없다. 대신 아크-벨의 항구를 짚는다. 거기엔 집으로 가는 길을 아는 이가 있을지도 모른다.\n남은 전원으로 장치 하나를 켤 수 있다.",["번역기     낯선 목소리를 알아듣는다","나침반     행성의 위치와 방향을 확인한다","저항기     이명과 공명 간섭을 줄인다"]]
		"route": return ["어디로 갈까?",s.news,[CHART[offers[0]][0],CHART[offers[1]][0]]]
		"signal":
			var contact=CHART[event][4]
			if s.gear==0:
				contact={7:"“여기는 17호! 모래가 선교까지 올라왔어요. 누구든 듣고 있으면 응답해 주세요!”",14:"“이곳은 잠든 이들의 땅이다. 저들을 유적 밖으로 보내 다오.” 낡은 수호자 뒤로 약탈선이 모여든다.",2:"“여기는 기상 관측… 도와….” 두 목소리가 조난 주파수 위에 겹친다."}.get(event,contact)
			return [CHART[event][3],contact,[CHART[event][5],{7:"구조 요청에 응답하지 않고 떠난다",4:"드릴을 그대로 두고 떠난다",15:"위치를 알리지 않고 지나간다",17:"대답하지 않고 농장을 지나친다"}.get(event,"그대로 지나간다")]]
		"approach":
			var a=ACTIONS[event]
			var opts=a[1].duplicate()
			if s.gear==0 and event==14: opts[1]="수호자의 말을 번역해 약탈선에 중계한다"
			opts.append("개입하지 않고 떠난다")
			return ["오르" if event!=7 else "수송선 선장",a[0],opts]
		"decision":
			var body=Places.TRUTH[event]
			if event==7: body=("견인줄이 팽팽해지며 수송선이 떠오른다. " if s.mode=="FLAPPY" else "모래를 빼내자 수송선의 추진기가 다시 돈다. ")+body
			if event==14 and s.gear==0: body+=" “그대도 이 선을 넘지 마라.”"
			return [CHART[event][0]+"  ·  통신",body,Places.RESPONSES[event]]
		"retry":
			var options=["같은 지점에서 다시 시도한다"]
			if s.tries>=2: options.append("속도를 낮춰 다시 시도한다")
			if event: options.append("조종실에서 다른 방법을 고른다")
			return ["오르","“발밑에 빛이 켜질 때 뛰어. 공중에서 한 번 더 뛸 수 있어.”" if s.mode=="RUN" else "“가운데를 맞춰야 해. 짧게 누르면 올라가고 손을 떼면 내려가.”",options]
		"chair": return ["옛 도시 부두  ·  수신 기록","“창가 자리, 비워 놨어.” 부두에서 넘어온 영상에 빈 의자가 하나 보인다. 오르가 옆자리를 빼 주고 팔걸이를 두 번 두드린다. 화면 아래로 항로 좌표가 흐른다.",["목소리를 저장하고 두 번 두드려 답한다","좌표만 성도에 옮긴다"]]
		"port": return ["아크-벨 항구","항구의 성도에 처음으로 태양계가 보인다. “변경 관문은 잠겨 있어요. 열쇠를 찾는다면 원형체 연구소에 들러 보세요.”\n"+("수송선이 보내 준 안전한 길이 성도에 겹쳐진다." if support else "연구소로 가려면 잔해 지대 옆을 지나야 한다."),["수송선의 안전선을 따라간다" if support else "오르와 잔해 지대 바깥길을 찾는다","항구에서 받은 항로를 그대로 쓴다"]]
		"lab": return ["원형체 연구소  ·  침묵 구역",["연구자의 설명이 번역된다. “반대 파동을 겹치면 그 위에 실린 기억까지 사라져요.”","나침반이 멎었다. 두 파형이 겹치자 표본에 실린 기억이 한 줄씩 지워진다.","저항기의 전원이 꺼졌는데도 조용하다. 역파를 받은 표본의 기억이 한 줄씩 사라진다."][s.gear]+" 연구자가 내게 묻는다. “당신도 방금 조용해졌습니까?”",["내 손목의 파형까지 대조해 기록한다","상쇄 방법만 적고 내 몸에 관한 질문은 피한다","기록을 남기지 않고 떠난다"]]
		"finish": return ["여섯 번의 항해","오르가 성도에 우리가 지나온 길을 잇는다.",["항해 일지를 연다","출항 화면으로 돌아간다"]]
	return ["","",[]]

func push(cmd):
	if typeof(cmd)!=TYPE_INT or cmd<0: return false
	match phase:
		"warp":
			if cmd!=ARRIVE: return false
			s.phase="arrival"
		"arrival":
			if cmd!=RECEIVE: return false
			s.phase="signal"
		"action":
			if cmd==MISS:
				s.tries+=1
				s.phase="retry"
			elif cmd==CLEAR:
				s.stages.append(s.mode)
				s.phase="decision" if event else "knock"
			else: return false
		_:
			if phase=="finish" or cmd>=page()[2].size(): return false
			decide(cmd)
	tape.append(cmd)
	return true

func route(news):
	s.leg=s.visits+1
	s.news=news
	s.phase="route"

func start_action(kind,task):
	s.tries=0
	s.slow=false
	s.task=task
	s.mode=kind
	s.phase="action"

func decide(a):
	match phase:
		"intro": start_action("RUN","무너진 격벽까지 달리기")
		"knock":
			s.knocks+=1
			if s.knocks==2: s.phase="rescue"
		"rescue":
			s.v[0 if a==0 else 2]+=1
			if a==0: s.bond+=1
			write("격벽 너머의 오르","오르의 어깨를 받쳐 함께 빠져나왔다." if a==0 else "출구를 확보하자 오르가 내 발자국을 따라왔다.")
			s.phase="gear"
		"gear":
			s.gear=a
			s.v[[0,3,2][a]]+=1
			write(GEAR[a],["오르의 목소리가 처음으로 말이 되어 들린다.","성도에 가까운 행성들의 위치가 잡혔다.","귓속을 긁던 잡음이 잦아들었다."][a])
			s.mode=""
			route("초침이 한 칸 가는 사이 손목 안쪽이 두 번 뛰었다. 오르가 성도에 두 곳을 표시한다.")
		"route":
			s.previous=event
			s.place=offers[a]
			s.method=""
			s.mode=""
			s.approach=-1
			s.news=""
			s.stages=[]
			s.task=""
			s.tries=0
			s.slow=false
			s.phase="warp"
		"signal":
			if a: complete(-1)
			elif event in ACTIONS: s.phase="approach"
			elif event in Places.RESPONSES:
				s.method=CHART[event][5]
				s.phase="decision"
			else:
				s.method=CHART[event][5]
				complete(0)
		"approach":
			if a==2: complete(-1)
			else:
				s.method=page()[2][a]
				s.approach=a
				var how=ACTIONS[event][2][a]
				if how: start_action(how,ACTIONS[event][3][a])
				else: s.phase="decision"
		"retry":
			if event and a==page()[2].size()-1:
				s.phase="approach"
				s.approach=-1
				s.method=""
				s.mode=""
			else:
				s.slow=a==1
				s.phase="action"
		"decision": complete(a)
		"chair":
			if a==0: s.bond+=1
			s.v[3 if a==0 else 1]+=1
			var answer="똑, 똑. 오르가 내 박자에 맞춰 다시 팔걸이를 두드린다." if a==0 else "좌표가 켜진다. 오르는 화면 속 의자를 한 번 더 본다."
			write("빈 의자",answer)
			route(answer)
		"port":
			s.assisted=support and a==0
			var report=""
			if s.assisted: report="수송선  “짐까지 지켜 줘서 고맙습니다. 다음 착륙 지점도 표시해 뒀어요.”" if s.cargo=="A" else "수송선 지도를 펼치자 다음 착륙 지점과 안전한 길이 표시된다."
			elif a==0: report="오르가 잔해 가장자리를 따라 먼 길을 짚는다. 늦었지만 연구소가 보인다."
			else: report="항구의 안내등이 하나씩 켜진다. 마지막 등 너머에 연구소가 있다."
			write("아크-벨",report)
			route(report)
		"lab":
			s.W=a!=2
			s.v[[3,4,2][a]]+=1
			write("침묵 구역",["내 파형을 대조했다. 상쇄하면 실린 기억도 지워진다.","방법만 남겼다. 내 몸의 일은 답하지 않았다.","기록하지 않았다. 떠나는 순간 이명이 다시 들렸다."][a])
			s.phase="finish"

func add(delta):
	for i in 5: s.v[i]+=int(delta[i])

func complete(answer):
	var result="pass"
	var outcome=CHART[event][0]+"에서 멀어졌다. 그 뒤에 무슨 일이 있었는지는 모른다."
	if answer>=0:
		result="ABC"[answer]
		var entry=data[code]
		if s.approach>=0:
			var idx=(1-s.approach) if event==7 else s.approach
			add(entry.ways[idx].delta)
		var choice=entry.options[answer]
		add(choice.delta)
		outcome=choice.after
		if event==4: s.wave=answer!=1
		if event==7:
			s.cargo=result
			outcome=["수송선  “화물까지 지켜 주셨군요. 안전한 길을 보내 드릴게요.”","선장이 다음 구간의 안전선이 표시된 지도를 보내 왔다.","모래가 가라앉는 간격을 기록했다. 수송선은 먼저 떠났다."][answer]
		if event==15 and answer==0: outcome="추적등이 꺼졌다. 드론들의 불빛은 남았다. 해적선이 민간 항로에서 기수를 돌린다."
		if event==32: outcome="“다음 열차는 두 분이 모두 타시면 출발합니다.” 빈 의자 두 개에 노란 불이 켜진다."
		if event==31: outcome="큰 기계의 불은 꺼졌다. 품속에서 작은 드론의 초록 불빛이 한 번 더 깜박인다."
	else:
		s.method="지나간다"
	var line=s.method
	if answer>=0 and event in Places.RESPONSES: line+="  ·  "+Places.RESPONSES[event][answer]
	write(CHART[event][0],line+"\n"+outcome)
	s.history.append({"leg":s.leg,"event":code,"place":event,"method":s.method,"result":result,
		"modes":s.stages.duplicate(),"v":s.v.duplicate(),"body":outcome})
	s.news=outcome
	s.visits+=1
	s.mode=""
	match s.visits:
		2: s.phase="chair"
		4: s.phase="port"
		6: s.phase="lab"
		_: route(outcome)
