extends RefCounted
## State changes only through push(). A recording is a sequence of choices and course outcomes.
const ORDER = ["P-1","P-2","P-3","1-1","01","02","1-2","03","04","1-3","2-1","05","06","2-2","07","08","2-3","09","3-1","10","11","12","13","14","3-2","4-1","4-2","4-3","4-4","15","16","17","18","5-1","5-2"]
const PAIRS = [[2,1],[17,20],[7,4],[31,29],[9,5],[25,21],[10,6],[28,23],[49,48],[40,42],[61,51],[41,46],[52,54],[63,59],[84,85],[73,71],[81,75],[88,86]]
const GEAR = ["번역기","나침반","저항기"]
const TRAITS = ["연대","결단","경계","직시","자아"]
const MODES = ["원격","행성런","비행","사격"]
const ENDINGS = {"A":"침묵을 건너온 낯선 이","B":"시계만 돌아간 궤도","C":"붉은 귀향","D":"아주 잠깐, 집이었던 곳","E":"제3의 고향"}
const ROUTE_HELP = {
	1:["B",1,"유랑선 선장   “등대가 보입니다. 고마워요. 오른쪽 암초 조심하세요.”"],
	2:["A",0,"풀어 준 관측 드론이 구름 사이로 열린 길을 그린다."],
	7:["AB",0,"수송선이 모래를 피할 길을 보냈다. 첫 파편이 들이닥친다."],
	8:["A",2,"되살아난 비콘이 항로 가장자리를 밝힌다."],
	13:["AC",2,"회색 마을에서 포탑의 사각을 짚어 준다."],
	15:["A",2,"민간 수송선   “해적은 물러갔습니다. 왼쪽으로 오세요.”"],
	21:["AC",2,"살아남은 조난선이 위험 구역을 표시했다."],
	25:["B",2,"웃음소리를 주고 얻은 정밀 유도선이 들어온다."],
	27:["B",2,"징수선을 벗어난 우회로가 성도에 떠오른다."],
	36:["AC",3,"의료선이 검문소의 사각을 알린다."],
	45:["A",3,"풀려난 배에서 매복 경고가 온다."],
	46:["A",3,"공장에서 만든 첫 비콘이 켜진다."],
	57:["AC",3,"해적이 봉쇄선 뒤편의 통로를 보냈다."],
	40:["AC",5,"벙커에서 찾은 주파수로 모체의 교란을 줄인다."],
	42:["ABC",5,"용병단의 밀수 항로를 따라 첫 사선을 피한다."],
	71:["ABC",5,"봉쇄망이 열리는 시점이 표시된다."],
	78:["C",5,"기록해 둔 반사 동작이 첫 충격을 흘려보낸다."],
	79:["B",5,"모체의 사격 주기를 한발 앞서 읽는다."],
	80:["BC",5,"척후선 암호로 매복을 피할 길을 찾는다."],
	81:["A",5,"저항군   “그날 우리를 빼 줬지. 이번엔 우리가 옆을 맡는다.”"],
	82:["AB",5,"양쪽이 사격을 멈추는 순간을 표시한다."],
	83:["A",5,"가짜 조난 신호를 피해 바깥으로 돈다."]}
const CLUES = {4:["AC","협곡의 돌과 이 산맥이 같은 박자로 울린다."],28:["B","전사의 기록에 있던 식별 파형이 내 파형과 겹친다."],35:["C","성운에서 돌아온 반사파는 내 몸에서 나왔다."],37:["C","소음 너머의 원래 목소리와 내 숨이 겹친다."],41:["A","해부도의 흉터가 내 손등에서 사라져 간다."],66:["C","폭풍에서 떼어 둔 파동을 반대로 겹친다."]}
static var data = {}
var s: Dictionary
var tape = []
var seed_value: int
var run_id: String
var phase: String:
	get: return s.phase
var id: String:
	get: return ORDER[s.cursor]
var event: Dictionary:
	get: return data.events.get(s.event,{})
var num: int:
	get: return int(s.event.substr(1))
var chapter: int:
	get:
		if "-" in id: return int(id.left(1))
		return 1 if int(id)<=4 else (2 if int(id)<=8 else (3 if int(id)<=14 else 4))

func _init(draw_seed=0,run=""):
	if not data: data=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/voyage18.json"))
	seed_value=draw_seed
	run_id=run if run else "%d-%06d" % [Time.get_unix_time_from_system(),randi()%1000000]
	s={"cursor":0,"phase":"main","v":[0,0,0,0,0],"gear":-1,"bond":0,"W":false,"T":false,"chain":0,"ending":"",
		"used":[],"offers":[],"event":"","approach":-1,"visits":0,"history":[],"book":[],"answers":{},"pending":[],"support":[],"replies":[],
		"mode":0,"queue":[],"dest":"","tries":0,"assist":false,"courses":[],"scanned":false}
	memory(1)

func memory(n):
	for j in [n,n+1]: log_key("MEM_%02d"%j)

func log_key(key,extra=""):
	var r=data.records[key]
	s.book.append({"key":key,"title":r[0],"body":r[1]+extra,"reply":""})

func reply(n,message):
	for line in s.book:
		if line.key.begins_with("LOG_S%02d_"%n): line.reply=message

func can_talk():
	return s.gear==0 or (s.gear==1 and s.v[3]>=3) or (s.gear==2 and max(s.v[0],s.v[4])>=3)

static func leader(v):
	for i in [4,0,3,1,2]:
		if v[i]==v.max(): return i
	return -1

static func resolve(v,bond,w,truce,chain):
	if chain==4 and v[3]>=5 and v[4]>=3: return "E"
	if bond<=1 and v[0]<4 and v[2]==v.max(): return "D"
	var top=leader(v)
	if top==1 and not (w and truce): return "C"
	if w and top in [0,1,4]: return "A"
	return "B"

func pair(k):
	var fixed=PAIRS[k-1].duplicate()
	if k==12 and s.chain==1: fixed=[58,41]
	if k==18 and s.chain==3: fixed=[87,88]
	if seed_value==0: return ["S%02d"%fixed[0],"S%02d"%fixed[1]]
	var reserve={7:10,12:58 if s.chain==1 else 0,16:73 if s.chain==2 else 0,18:87 if s.chain==3 else 88}.get(k,0)
	var bounds=[1,35] if k<=8 else ([35,66] if k<=14 else [66,89])
	var choices=[]
	var offered=["S%02d"%reserve] if reserve else []
	var pick=RandomNumberGenerator.new()
	pick.seed=seed_value*100+k
	for n in range(bounds[0],bounds[1]):
		var key="S%02d"%n
		if key in s.used or n in [10,58,87] or (n==88 and k<18) or n==reserve: continue
		var info=data.events[key]
		if (info.ways.size()>0)!=(k in [1,3,5,7,10,12,16]): continue
		if (info.options.size()==1)!=(k in [4,14,15,18]): continue
		choices.append(key)
	while choices and offered.size()<2: offered.append(choices.pop_at(pick.randi_range(0,choices.size()-1)))
	if pick.randi()%2: offered.reverse()
	return offered

func remember():
	s.history.append({"id":id,"v":s.v.duplicate(),"bond":s.bond,"W":s.W,"T":s.T,"chain":s.chain,"event":s.event,"approach":s.approach,"log":s.book.back().key})

func advance():
	if "-" in id: remember()
	s.cursor+=1
	s.phase="main"
	s.offers=[]
	s.event=""
	s.approach=-1
	s.scanned=false
	if id=="2-2": s.phase="listen"
	if id=="1-1": memory(3)
	if id=="2-1": memory(5)
	if id=="3-1": memory(7)
	if id=="4-3":
		for n in [28,35,37,41]: clue(n)
	if id=="5-2":
		s.ending=resolve(s.v,s.bond,s.W,s.T,s.chain)
		if s.ending=="A": clue(66)
		log_key("MAIN_52")
		remember()
		s.phase="ending"
	if not "-" in id:
		s.offers=pair(int(id))
		s.phase="route"

func clue(n):
	if s.answers.has(n) and s.answers[n] in CLUES[n][0]: reply(n,CLUES[n][1])

func add(points):
	for j in 5: s.v[j]+=int(points[j])

func respond(offered,axis,other):
	s.v[axis if offered else other]+=1
	if offered: s.bond+=1

func finish_event(i):
	var o=event.options[i]
	var letter="ABC"[i]
	if s.approach>=0: add(event.ways[s.approach].delta)
	add(o.delta)
	s.answers[num]=letter
	var body=o.text+"\n"+o.after
	if s.approach>=0: body=event.ways[s.approach].label+"  ·  "+body
	if event.options.size()==1: body=event.truth+"\n"+o.after
	s.book.append({"key":o.key,"title":event.name,"body":body,"reply":""})
	if num==[10,58,73,87,0][s.chain] and letter=="A":
		s.chain+=1
		reply(num,["","수정 산맥의 화음을 기록했다.","거인이 다음 화음을 보냈다.","동면 코어가 세 번째 소리를 냈다.","성역의 위치를 저장했다."][s.chain])
	if num in ROUTE_HELP and letter in ROUTE_HELP[num][0]: s.pending.append(num)
	s.visits+=1
	remember()
	s.phase="effect"

func help_line(n):
	var msg=ROUTE_HELP[n][2]
	if n==7 and s.answers[n]=="A": msg+=" 선장   “화물까지 지켜 주셔서 고맙습니다.”"
	return msg

func activate(expire=false):
	for n in s.pending.duplicate():
		var act=ROUTE_HELP[n][1]
		if expire and (not act or act>chapter): continue
		if not expire and act and act!=chapter: continue
		if n==2 and not (num in [5,7,9,37,66] or id=="1-3"):
			if id=="5-1":
				reply(n,"다른 폭풍을 만나지 않아 우회선을 쓰지 않았다.")
				s.pending.erase(n)
			continue
		s.pending.erase(n)
		var msg=help_line(n)
		if expire: msg="출항 직전에 도착한 교신  ·  "+msg
		else: s.support.append(n)
		s.replies.append(msg)
		if expire: reply(n,msg)

func course(modes,after):
	s.queue=modes.duplicate()
	s.dest=after
	setup()

func setup():
	s.tries=0
	s.assist=false
	s.mode=s.queue.pop_front()
	s.phase="course"
	if not (id=="5-1" and s.mode==3):
		s.support=[]
		s.replies=[]
	if s.mode==2: activate()

func cleared(crisis):
	s.courses.append({"id":id,"event":s.event,"mode":s.mode,"retries":s.tries,"assist":s.assist,"crisis":crisis,"help":s.support.duplicate()})
	if crisis: s.phase="recover"
	else: leave_course()

func leave_course():
	for n in s.support: reply(n,help_line(n))
	if s.queue:
		setup()
		return
	s.mode=0
	s.support=[]
	s.replies=[]
	if id=="3-2": activate(true)
	if id=="1-3": log_key("MAIN_13")
	if id=="3-1": log_key("MAIN_31")
	if id=="5-1": log_key("MAIN_51")
	if s.dest=="advance":
		advance()
	else: s.phase=s.dest

func main_count():
	return {"P-3":3,"1-2":2,"2-2":3,"2-3":2,"4-4":2 if can_talk() else 1}.get(id,1)

func count():
	match phase:
		"main": return main_count()
		"rescue": return 2
		"route": return s.offers.size()
		"confirm": return 2
		"site": return maxi(1,event.ways.size())
		"decision": return event.options.size()
		"retry": return 2 if s.tries>=2 else 1
		"ending": return 0
		"course": return 3
		_: return 1

func push(i):
	if i<0 or i>=count(): return false
	tape.append(i)
	match phase:
		"main": main_pick(i)
		"route":
			s.event=s.offers[i]
			s.phase="confirm"
		"confirm":
			if i:
				s.event=""
				s.phase="route"
			else:
				s.used.append_array(s.offers)
				s.phase="look" if num==7 else "site"
				if num==10: clue(4)
		"look": s.phase="site"
		"listen":
			s.scanned=true
			s.phase="main"
		"site":
			if event.ways:
				s.approach=i
				var mode=int(event.ways[i].mode)
				if mode: course([mode],"decision")
				else: s.phase="decision"
			elif event.options.size()==1: s.phase="observe"
			else: s.phase="decision"
		"observe": finish_event(0)
		"decision": finish_event(i)
		"effect","depart","answer","arrival","proof","escape":
			s.replies=[]
			advance()
		"course":
			if i==0:
				s.tries+=1
				s.phase="retry"
			else: cleared(i==2 or s.tries>0)
		"retry":
			s.assist=s.assist or i==1
			s.phase="course"
		"recover": leave_course()
		"rescue":
			respond(i==0,0,2)
			log_key("MAIN_P2"+"AB"[i])
			advance()
		"port":
			log_key("MAIN_21")
			advance()
		"truth": s.phase="pin"
		"pin":
			log_key("MAIN_43")
			s.phase="key"
		"key":
			log_key("MAIN_43_GATE")
			advance()
	return true

func main_pick(i):
	match id:
		"P-1":
			log_key("MAIN_P1")
			advance()
		"P-2": course([1],"rescue")
		"P-3":
			s.gear=i
			s.v[[0,3,2][i]]+=1
			log_key("MAIN_P3")
			log_key("MAIN_P3_"+["TRAN","COMP","RESI"][i])
			course([2],"advance")
		"1-1":
			log_key("MAIN_11")
			advance()
		"1-2":
			respond(i==0,3,1)
			log_key("MAIN_12"+"AB"[i])
			s.phase="answer"
		"1-3":
			course([2],"arrival")
		"2-1": course([1],"port")
		"2-2":
			s.W=i!=2
			s.v[[3,4,2][i]]+=1
			log_key("MAIN_22"+"ABC"[i],[" 연구자의 말을 직접 들었다."," 바늘까지 멈춰 있었다."," 전원이 꺼져도 조용했다."][s.gear])
			s.phase="answer"
		"2-3":
			respond(i==0,0,1)
			log_key("MAIN_23"," 오르에게 신호를 돌려줬다." if i==0 else " 출항을 서둘렀다.")
			s.replies=[]
			activate(true)
			s.phase="depart"
		"3-1":
			course([2,3],"advance")
		"3-2": course([3,1],"arrival")
		"4-1": advance()
		"4-2":
			log_key("MAIN_41")
			advance()
		"4-3": course([1],"truth")
		"4-4":
			s.T=can_talk() and i==0
			s.v[0 if s.T else 1]+=1
			log_key("MAIN_44A" if s.T else "MAIN_44B")
			s.phase="proof"
		"5-1":
			course([2,3],"advance")
