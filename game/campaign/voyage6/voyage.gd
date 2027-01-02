extends RefCounted
## Only decisions and completed physical objectives enter the replay.
## Transient velocity and collisions are kept by Helm. Never load a v0.15 slot.
const GEAR=["번역기","나침반","저항기"]
const PLACES=["불시착 지점","채굴 협곡","여름 농장","수호자 위성","빈 정거장","모래 행성","폐기 위성"]
const EVENTS=["","S04","S17","S14","S32","S07","S15"]
const TRAITS=["연대","결단","경계","직시","자아"]
const ARRIVE=10
const OUTER=11
const REACH=12
const MISS=13
const CHAIR=14
const HARBOR=15
const SAFE=16
const SILENCE=18
const BYPASS=19
const ECHO=20
const ORBIT=["orbit","quiet"]
const MOVING=["flight","orbit","quiet","scan","divert","hook","pull","trace","lab"]
const RUNNING=["wreck","canyon","sand"]
var seed_value=16
var run_id=""
var tape=[]
var s={}
var phase:
	get: return s.phase
var id:
	get: return "P-1" if phase=="intro" else ("%02d"%s.leg)
var event:
	get: return EVENTS[s.leg]
var moving:
	get: return phase in MOVING
var running:
	get: return phase in RUNNING

func _init(_seed=16,run=""):
	run_id=run if run else "v16-%d-%06d"%[Time.get_unix_time_from_system(),randi()%1000000]
	s={"phase":"intro","leg":0,"visits":0,"v":[0,0,0,0,0],"gear":-1,"bond":0,"W":false,
		"chair":false,"harbor":false,"wave":false,"tow":"","safe":false,"outer":false,
		"examined":false,"echo":false,"tries":0,"method":"","book":[],"history":[],"news":"",
		"back":"","knocks":0,"version":16}
	note("회중시계","뚜껑 안의 사진이 닳아 있다. 식탁으로 돌아가겠다던 약속은 기억난다.")

func note(title,description):
	s.book.append({"leg":s.leg,"title":title,"body":description})

func has_path():
	return s.tow in ["A","B"]

func flight(n):
	s.leg=n
	s.method=""
	s.back=""
	s.tries=0
	s.phase="flight"

func story():
	# A choice is always an action in the present scene.
	match phase:
		"intro": return ["멎은 시계","바이저에 금이 갔다. 왼쪽 쇄골이 또 욱신거린다. 훈련 때 박은 핀 때문일까.\n발치에 떨어진 시계를 열었다. 식탁에 둘러앉은 얼굴들. 돌아가겠다고 약속했는데.\n저 멀리 아르고-4의 격벽 안쪽에서 금속을 두드리는 소리가 난다.",["시계를 챙겨 잔해 너머로 달린다"],"clock"]
		"knock": return ["똑, 똑","기계 팔이 잔해 사이로 보인다. 문이 안쪽에서 걸렸다.\n“살아 있으면 두 번 두드려.”\n격벽을 직접 두드려 신호를 보낸다.",["격벽을 두드린다"],"31"]
		"rescue": return ["돌아온 두 번의 소리","낡은 스패너가 격벽을 두 번 친다. 틈을 넓히자 정비 기계 하나가 몸을 일으킨다. 이름표에 적힌 두 글자, 오르.\n천장에서 모래가 쏟아진다. 오르의 어깨가 꺾여 있다.",["오르의 어깨를 받쳐 함께 빠져나간다","먼저 안전한 출구를 찾아 오르를 이끈다"],"31"]
		"gear": return ["하나만 켤 수 있다","오르가 고친 성도에 지구가 없다. 대신 금속 손가락이 아크-벨을 짚는다. 집으로 갈 길을 아는 이가 거기 있을지도 모른다.\n남은 전원으로 비상 장치 한 칸을 살릴 수 있다.",["번역기    외계인의 목소리를 알아듣는다","나침반    다음 목적지의 위치와 방향을 본다","저항기    이명과 공명으로 생긴 간섭을 줄인다"],"gear"]
		"retry": return ["발을 헛디뎠다","오르가 바닥을 가리킨다. 밝은 표시가 켜질 때 한 번 뛰면 된다. 공중에서 한 번 더 뛸 수 있다.",["다시 뛴다"]+(["낮은 장애물로 천천히 뛴다"] if s.tries>=2 else [])+(["탐사를 멈추고 궤도로 돌아간다"] if s.leg else []),"09"]
		"stone": return ["돌 안에서 오는 소리","드릴 아래의 바위가 한 번씩 들썩인다. 단단한 껍질 안에서 무언가가 숨을 쉰다.\n굴착기를 끄면 움직임을 멈출 수 있다. 옆에는 이미 떨어진 결정이 쌓여 있다.",["드릴을 멈추고 벌어진 틈을 덮는다","떨어진 결정만 챙겨 물러난다","오르와 함께 규소의 떨림을 녹음한다"],"17"]
		"farmer": return ["두 사람 몫","낡은 기계가 푸른 결정을 쌓고 있다. “짝이 오면 저 너머 밭으로 갈 거예요. 둘이 쓰려면 이 정도는 있어야지요.”\n오르가 내게만 수색 기록을 띄운다. 짝이 돌아오다 파괴된 건 40년 전이다.\n“오는 길에 못 보셨어요?”",["수색 기록을 보여 주고 새 좌표를 건넨다","짝이 쓰던 주파수로 짧은 안부를 보내 준다","말없이 결정 하나만 받아 돌아선다"],"17"]
		"chair": return ["창가에 남은 의자","방금 지나온 농장 너머, 버려진 도시의 부두. 빈 의자 옆에서 오래된 인사말이 반복된다.\n“창가 자리, 비워 놨어.”\n오르가 의자를 빼 주고 팔걸이를 두 번 두드린다. 발신기 아래로 좌표가 흐른다.",["목소리를 저장하고 두 번 두드려 답한다","좌표만 옮겨 먼저 배로 돌아간다"],"16"]
		"guard": return ["아직 겨누고 있다",("경고를 들은 약탈선들이 물러났다." if s.gear==0 and s.method==encounter()[2] else "약탈선들이 진로를 바꿨다.")+" 낡은 수호자의 포구가 우리 쪽으로 돌아온다.\n"+("“더 오지 마라. 아래엔 잠든 이들이 있다.”" if s.gear==0 else "포구 아래에 그려진 경계선이 붉게 점멸한다. 아래는 고대 유적이다."),["신호를 낮추고 경계선 밖으로 물러난다","유적의 좌표만 기록해 떠난다"],"31"]
		"cargo": return ["이제 두 배 모두 떠 있다","마지막 모래가 흘러내린다. 수송선은 빠져나왔지만 우리 추진구에 모래가 잔뜩 끼었다.\n선장이 화물칸을 연다. “그냥 가시게요? 뭐라도 가져가세요.”",["짐은 그대로 두고 오르와 노즐을 턴다","다음 길을 물어 수송선의 지도를 받는다","화물 대신 모래의 정전기만 측정한다"],"07"]
		"pirate": return ["전선 끝의 드론들","“우리 배의 추적기를 떼어 줘. 경비정이 날 잡아가면 이 녀석들 전기도 끊겨.”\n빼앗은 전력으로 드론 50기가 살아 있다. 해적의 배를 풀어 주면 다른 민간선이 위험해질 수 있다.",["민간선은 건드리지 않겠다는 약속을 받고 떼어 준다","경비정에 알리고 몇 기만 내 전원에 연결한다","배선 기록만 남기고 관여하지 않는다"],"07"]
		"silence": return ["침묵 구역",["연구자의 말이 자막으로 뜬다. “반대 파동을 겹치면 연결이 끊어져요. 그 위에 실린 기억까지요.”","손끝으로 건드려 봐도 나침반이 꿈쩍하지 않는다. 계기판의 두 파형이 겹치자 표본의 기억이 한 줄씩 사라진다.","저항기의 전원까지 꺼졌는데 조용하다. 실험대에서 역파를 받은 표본의 기억도 하나씩 사라진다."][s.gear]+"\n연구자가 내 손목을 잡는다. “당신도 방금 조용해졌습니까?”",["내 손목의 파형까지 대조해 원리를 기록한다","상쇄 방법만 적고 내 몸에 관한 질문은 피한다","손을 빼고 침묵 구역을 떠난다"],"wave"]
		"finish": return ["여섯 번째 항해를 마쳤다","오르가 성도에 우리가 지나온 길을 잇는다. 창가에는 여전히 지구가 없다.\n연구소 밖, 전선으로 향하는 배들이 하나둘 불을 켠다.",["항해 일지를 읽는다","출항 화면으로 돌아간다"],"track"]
	return ["","",[],""]

func encounter():
	match s.leg:
		1: return ["채굴기 아래 바위가 들썩인다", "지표로 내려가 조사", "상공에서 파형 추적"]
		2: return ["밭에 선 기계가 두 사람 몫의 결정을 쌓는다", "농장에 교신", ""]
		3: return ["약탈선이 낡은 수호자를 둘러쌌다", "유인 신호를 남겨 따돌리기", "수호자의 경고를 약탈선에 중계" if s.gear==0 else ""]
		4: return ["무인 승강장에 출항 안내가 켜진다", "마지막 방송 듣기" if not s.echo else "", ""]
		5: return ["수송선이 모래 속으로 가라앉는다", "기체로 견인", "내려서 고리 걸기"]
		6:
			if s.outer and not s.examined: return ["경비정이 수배선의 좌표를 묻는다", "전선 끝을 먼저 확인", "좌표를 바로 전송"]
			return ["해적선의 전선 끝에서 드론들이 깨어난다", "해적선과 교신", ""]
	return ["","",""]

func finish(code,description,points=[],skipped=false):
	for j in points: s.v[j]+=1
	s.visits+=1
	s.news=description
	note(PLACES[s.leg],description)
	s.history.append({"leg":s.leg,"event":event,"result":code,"method":s.method,"skipped":skipped,"v":s.v.duplicate(),"bond":s.bond})
	if s.leg==6: s.phase="lab"
	else: flight(s.leg+1)

func leave():
	if s.leg==4:
		finish("heard" if s.echo else "drift","빈 승강장의 마지막 안내가 멀어졌다." if s.echo else "빈 의자 위로 노란 불빛이 지나갔다. 정거장이 멀어진다.")
	else:
		finish("pass",["","드릴 소리가 멀어진다. 우리는 협곡을 지나쳤다.","결정을 쌓는 손이 멀어진다.","수호자의 신호가 성도 밖으로 사라졌다.","","모래폭풍을 벗어났다. 수송선의 뒷일은 알 수 없다.","경비정의 호출이 멀어진다. 수배선은 그대로 지나쳤다." if s.outer and not s.examined else "멀어지는 드론들의 불빛을 뒤로하고 연구소로 향했다."][s.leg],[],true)

func push(cmd):
	if cmd<0: return false
	if running:
		if cmd==MISS:
			s.tries+=1
			s.back=phase
			s.phase="retry"
		elif cmd==REACH:
			s.phase={"wreck":"knock","canyon":"stone","sand":"cargo"}[phase]
		else: return false
	elif moving:
		if not physical(cmd): return false
	elif phase=="finish" or cmd>=story()[2].size(): return false
	else: decide(cmd)
	tape.append(cmd)
	return true

func physical(cmd):
	if phase=="flight":
		if cmd==CHAIR and s.leg==3 and not s.chair:
			s.phase="chair"
		elif cmd==HARBOR and s.leg==5 and not s.harbor:
			s.harbor=true
			note("아크-벨","항구의 성도에서 태양계를 찾았다. 잠긴 관문의 키를 찾아 원형체 연구소로 간다.")
		elif cmd==SAFE and s.leg==6 and has_path() and not s.safe:
			s.safe=true
			note("수송선의 회신","선장이 준 안전선으로 잔해를 빠져나왔다."+(" “화물까지 지켜 주셔서 고맙습니다.”" if s.tow=="A" else " 전송받은 지도를 펼쳤다."))
		elif cmd in [ARRIVE,OUTER] and (cmd!=OUTER or s.leg==6):
			if (s.leg==3 and not s.chair) or (s.leg==5 and not s.harbor): return false
			s.outer=cmd==OUTER
			s.phase="quiet" if s.leg==4 else "orbit"
		else: return false
	elif phase in ORBIT:
		if cmd==BYPASS: leave()
		elif cmd==ECHO and s.leg==4 and not s.echo:
			s.echo=true
			note("출발 안내","“다음 열차는 두 분이 모두 타시면 출발합니다.” 빈 의자 둘이 서로를 바라보고 있었다.")
		elif cmd in [0,1] and encounter()[1+cmd] and s.leg!=4:
			s.method=encounter()[1+cmd]
			match s.leg:
				1: s.phase="canyon" if cmd==0 else "scan"
				2: s.phase="farmer"
				3: s.phase="divert" if cmd==0 else "guard"
				5: s.phase="hook" if cmd==0 else "sand"
				6:
					if s.outer and not s.examined:
						if cmd==0: s.phase="trace"
						else: finish("patrol","경비정이 해적선을 나포했다. 뒤늦게 보인 드론 50기의 불빛이 꺼졌다.",[1])
					else: s.phase="pirate"
		else: return false
	elif phase=="lab":
		if cmd!=SILENCE: return false
		s.phase="silence"
	elif phase in ["scan","divert","hook","pull","trace"]:
		if cmd==BYPASS: leave()
		elif cmd==REACH:
			if phase=="trace": s.examined=true
			s.phase={"scan":"stone","divert":"guard","hook":"pull","pull":"cargo","trace":"orbit"}[phase]
		else: return false
	else: return false
	return true

func decide(a):
	match phase:
		"intro": s.phase="wreck"
		"knock":
			s.knocks+=1
			if s.knocks==2: s.phase="rescue"
		"rescue":
			s.v[0 if not a else 2]+=1
			if not a: s.bond+=1
			note("격벽 너머의 오르","어깨를 받쳐 함께 일어났다." if not a else "먼저 출구를 확인했다. 오르가 발자국을 따라왔다.")
			s.phase="gear"
		"gear":
			s.gear=a
			s.v[[0,3,2][a]]+=1
			note(GEAR[a],["오르의 첫마디가 들렸다. “집을 찾는 거지?”","바늘 끝에 첫 행성이 잡혔다.","귓속을 긁던 잡음이 잦아들었다."][a])
			flight(1)
		"retry":
			if s.leg>0 and a==(2 if s.tries>=2 else 1): s.phase="orbit"
			else:
				s.phase=s.back
				s.back="slow" if a==1 else ""
		"stone":
			s.wave=a!=1
			finish("ABC"[a],["드릴을 끄자 껍질에 보랏빛 맥박이 돌아왔다.","결정을 챙겼다. 드릴은 계속 바위를 깎는다.","녹음이 끝났다. 오르가 같은 파형을 찾아보겠다고 한다."][a],[[0],[2],[3]][a])
		"farmer":
			finish("ABC"[a],["기록을 읽은 기계가 결정을 내려놓고 처음으로 하늘을 본다.","안부를 들은 기계가 더 힘차게 결정을 쌓는다.","결정 하나를 건넨 손이 다시 흙을 파기 시작한다."][a],[[3,4],[0],[2]][a])
		"chair":
			s.chair=true
			if not a: s.bond+=1
			s.v[3 if not a else 1]+=1
			s.news="똑, 똑. 오르와 함께 목소리를 저장했다." if not a else "좌표를 옮겼다. 오르는 혼자 남은 의자를 한 번 더 본다."
			note("빈 의자",s.news)
			s.phase="flight"
		"guard":
			finish("withdraw" if not a else "record","수호자도 천천히 포구를 내렸다." if not a else "유적의 좌표를 남겼다. 수호자는 자리를 지켰다.",[0 if not a else 3])
		"cargo":
			s.tow="ABC"[a]
			finish(s.tow,["선장  “짐까지 지켜 줘서 고맙습니다. 아래쪽 길로 오세요.”","수송선에서 받은 지도에 아래쪽 안전선이 표시됐다.","선장에게 작별을 고했다. 모래에서 잰 정전기 파형을 기록했다."][a],[[0],[1],[3]][a])
		"pirate":
			finish("ABC"[a],["추적등이 꺼졌다. 드론들은 살아 있다. 해적선이 민간 항로에서 기수를 돌린다.","경비정이 해적선을 붙잡았다. 우리 배에 이은 드론 몇 기만 살아났다.","전선을 기록했다. 배가 멀어질 때까지 드론들의 불빛이 보였다."][a],[[4],[1],[3]][a])
		"silence":
			s.W=a!=2
			s.v[[3,4,2][a]]+=1
			note("침묵 구역",["내 파형도 대조했다. 상쇄하면 실린 기억까지 사라진다.","상쇄 방법만 적었다. 내 몸에 관해선 답하지 않았다.","기록을 남기지 않았다. 밖으로 나오자 이명이 돌아왔다."][a])
			s.phase="finish"
