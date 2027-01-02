extends "res://campaign/voyage018/voyage.gd"
const Scenes=preload("res://campaign/voyage019/encounters.gd")
const SHIELD=14
var original=false

func _init(key=0,run=""):
	super(key,run)
	if not run: run_id="v019-"+run_id.trim_prefix("v018-")
	s.version=19
	s.merge({"planned":"","hazard_name":"","drive_delay":0.,"delay_next":0.,"delay_reason":"",
		"hull":false,"blocked":0,"calibration":0,"cooling":0,"drop":false,"detected":false,
		"flight_bonus":0,"flight_sources":[],"port_path":-1,"ship_note":"","report":"",
		"ship_events":[],"memories":[],"lab_delay":0.,"rescue_note":""})

func page():
	var p=super()
	if original and phase in ["signal","approach","decision","result"]: return p
	match phase:
		"signal","approach":
			var lines=Scenes.LINES[event]
			p[0]=CHART[event][0]+"  ·  "+("번역기 수신" if s.gear==0 and lines.size()>2 else "관측")
			p[1]=lines[0]
			if s.gear==0 and lines.size()>2: p[1]+="\n“"+lines[2]+"”"
			if story.ways: p[2]=Scenes.METHODS[event]+["그대로 지나간다"]
		"decision":
			p[1]=Scenes.LINES[event][1]
			if event in Scenes.SHORT: p[2]=Scenes.SHORT[event]
		"retry":
			if is_ring and s.transit=="storm":
				p[0]="자기 폭풍  ·  항로 이탈"
				p[1]="기체가 전류를 따라 밀린다. 푸른 틈의 높이를 보고 조금 일찍 움직이자."
				p[2][0]="폭풍 가장자리에서 다시 시도한다"
				if p[2].size()>2: p[2][2]="전류가 약한 외곽으로 우회한다"
			elif s.mode=="RUN" and event==4:
				p[1]="높은 암벽 앞에서는 첫 점프 직후 공중에서 한 번 더 뛰어."
		"port":
			if s.interruptions.size()==1:
				p[1]="항구 성도에서 태양계를 찾았다. “변경 관문은 잠겨 있어요. 열쇠를 찾으려면 원형체 연구소로 가세요.”\n오르가 두 길을 짚는다. 외곽엔 자기 폭풍이, 지름길엔 암석 띠가 있다."
				p[2]=["전류 사이로 난 바깥길을 찾는다","암석 띠를 지나는 지름길을 택한다"]
			else:
				p[1]="항구 성도에 태양계가 나타났다. 변경 관문은 잠겨 있다.\n“열쇠를 찾으시려면 원형체 연구소로 가세요.” 오르가 항로 두 곳을 짚는다."
				p[2]=["시간을 들여 잔해 바깥으로 돈다","항구가 보낸 직선 항로를 따른다"]
		"lab":
			p[1]=["“파동을 지우면 그 위에 얹혀 있던 기억도 사라집니다.”","나침반이 멎었다. 두 파형이 겹치자 표본의 기억이 한 줄씩 지워진다.","저항기의 불이 꺼졌다. 그래도 조용하다. 두 파형이 겹치자 표본의 기억이 사라진다."][s.gear]+" 연구자가 묻는다. “당신도 방금 조용해졌습니까?”"
	return p

# Resolve a single leg after the destination is locked. No preview discloses the planet's event.
func interruption():
	if s.leg==2 and (s.gear==2 or (seed_value+event)%3!=0):
		return "echo" if s.gear==2 or event==17 else "eclipse"
	if s.leg==3 and s.interruptions.is_empty():
		return "eclipse" if event==1 else "echo"
	if s.leg==4 and s.interruptions[0].leg==2 and not s.history.back().modes:
		if s.pending.has("S02"): return "storm"
		if event==32 or (seed_value+event)%4==0: return "ring"
	if s.leg==5 and s.interruptions.size()==1:
		return "storm" if s.port_path==0 else "ring"
	return ""

func push(cmd):
	if typeof(cmd)!=TYPE_INT or cmd<0: return false
	if cmd==SHIELD:
		if phase!="action" or s.mode!="FLAPPY" or not s.hull: return false
		s.hull=false
		s.blocked+=1
		s.ship_events.append({"leg":s.leg,"source":"S01A","use":"충돌 흡수","transit":s.transit})
		write("등대의 동력 셀","외판이 충격을 흡수했다. 기체를 바로잡았다. 동력 셀은 방전됐다.")
	elif phase=="warp" and s.transit=="lab_run":
		if cmd!=ARRIVE: return false
		s.transit=""
		s.phase="lab"
	elif phase=="warp" and s.transit in ["","eclipse","storm"]:
		if cmd!=ARRIVE: return false
		match s.transit:
			"":
				s.transit=s.planned
				if not s.transit: s.phase="arrival"
			"eclipse":
				write("두 겹의 그림자","두 위성이 겹쳤다. 잠시 사라졌던 별빛이 창으로 다시 쏟아졌다.")
				s.interruptions.append({"leg":s.leg,"kind":"eclipse","place":event})
				s.transit="resume"
			"storm":
				s.ring_active=true
				begin_flight("FLAPPY","자기 폭풍의 전류 사이로 비행")
	else:
		return super(cmd)
	tape.append(cmd)
	return true

func exit_ring(detour):
	var kind=s.transit
	super(detour)
	if kind=="storm":
		s.interruptions.back().kind="storm"
		s.book.back().title="자기 폭풍"
		s.book.back().body=("전류가 약한 외곽을 돌았다. " if detour else "전류 사이의 틈을 따라 빠져나왔다. ")+CHART[event][0]+" 방면으로 돌아왔다."

func decide(a):
	var before=phase
	var label=page()[2][a] if before in ["decision","signal","approach","port"] else ""
	super(a)
	match before:
		"route":
			s.planned=interruption()
			s.hazard_name="자기 폭풍" if s.planned=="storm" else "별고리"
			s.drive_delay=s.delay_next
			s.delay_next=0.
			s.rescue_note=""
			if s.drive_delay>0.:
				s.ship_events.append({"leg":s.leg,"use":"우회 또는 지연","seconds":s.drive_delay,"cause":s.delay_reason})
			if s.hull and not s.detected:
				s.detected=true
				s.rescue_note="등대 쪽에서 두 척의 조난등이 여전히 깜빡인다."
		"signal","approach":
			if s.approach>=0: s.method=label
		"decision":
			s.history.back().choice=label
		"result":
			if phase=="lab" and s.lab_delay>0.:
				s.transit="lab_run"
				s.phase="warp"
		"retry":
			if phase=="approach":
				s.flight_sources=[]
				s.flight_bonus=0
		"port":
			s.port_path=a
			if s.interruptions.size()==2 and a==0: delay(1.2,"잔해 외곽으로 우회")
			s.news=("외곽 항로를 성도에 표시했다." if a==0 else "항구에서 받은 항로를 성도에 표시했다.")
			s.book.back().body=s.news

func delay(seconds,reason):
	s.delay_next+=seconds
	s.delay_reason=reason

func begin_flight(kind,task):
	super(kind,task)
	if kind!="FLAPPY": return
	s.flight_sources=[]
	s.flight_bonus=0
	if s.calibration>0:
		s.flight_bonus+=32
		s.flight_sources.append("보정")
	if s.cooling>0:
		s.flight_sources.append("냉각")
	for src in ["S07","S01","S02"]:
		if not s.pending.has(src): continue
		if src=="S02" and (not is_ring or s.transit!="storm"): continue
		s.flight_sources.append(src)
		s.flight_bonus+=24 if src=="S07" else 18
	s.guide=""

func end_guide():
	if s.mode!="FLAPPY": return
	for src in s.flight_sources:
		if src=="보정": s.calibration-=1
		elif src=="냉각": s.cooling-=1
		else: s.pending.erase(src)
		s.applied.append({"source":src,"leg":s.leg,"ring":is_ring,"kind":s.transit})
	s.flight_sources=[]
	s.flight_bonus=0
	s.guide=""

func complete(answer):
	super(answer)
	if answer<0:
		s.report=""
		return
	var key=code+"ABC"[answer]
	s.report=apply_outcome(key)
	s.history.back().benefit=s.report
	s.book.back().benefit=s.report
	s.ship_events.append({"leg":s.leg,"source":key,"use":s.report})
	s.memories.append(key)

func apply_outcome(key):
	match key:
		"S07A":
			delay(1.35,"노즐에 남은 모래를 털며 우회")
			return "노즐 정비로 우회한다. 선장이 다음 비행의 안전선을 보내 왔다."
		"S07B": return "항로 지도 수신. 다음 비행에 통과 지점과 위험 구간을 표시한다."
		"S07C":
			delay(1.6,"정전기 측정 중")
			return "정전기를 측정하는 동안 출발이 늦어진다."
		"S04B","S14B","S02B":
			s.calibration+=1
			return "항로를 보정했다. 다음 비행에서 기체가 벗어나도 통과할 수 있는 폭이 넓어진다."
		"S17A","S17C":
			s.cooling+=1
			return "냉각 결정을 장착했다. 다음 비행 때 추진기를 조금 더 천천히 조절할 수 있다."
		"S20A":
			delay(1.4,"예비 팩을 남겨 에너지를 아끼며 우회")
			return "예비 동력 부품을 두고 왔다. 다음 항로는 우회한다."
		"S01A":
			s.hull=true
			return "등대의 동력 셀로 선체를 보강했다. 다음 비행 중 충돌을 한 번 막는다."
		"S01B":
			delay(1.25,"축전기를 등대에 연결하고 우회")
			return "유랑선들이 다음 비행의 위험 구간을 알려 준다. 축전기를 두고 가느라 우회한다."
		"S02A":
			var used=s.calibration>0
			if used: s.calibration-=1
			return ("보정 자료 하나를 비콘에 옮겼다. " if used else "예비 비콘을 남겼다. ")+"다음 자기 폭풍에 우회선이 보인다."
		"S05A","S05B":
			s.drop=key=="S05A"
			delay(1.5,"격납고 안의 방울을 보호하며 우회" if s.drop else "역위상 송출 뒤 출력을 낮춰 우회")
			return "방울을 격납고에 들였다. 다음 항로에서 거친 구간을 피한다." if s.drop else "역위상을 보낸 뒤 출력을 줄였다. 다음 길은 우회한다."
		"S21A","S21B","S21C","S15B":
			s.ship_note={"S21A":"두 배 모두 절반씩 수리했다.","S21B":"아르고-4의 수리가 끝났다.","S21C":"공용 부품을 조립하고 나니 시간이 꽤 흘렀다.","S15B":"예비 전력을 나눠 썼다. 연구소까지 우회한다."}[key]
			s.lab_delay={"S21A":.9,"S21B":0.,"S21C":1.8,"S15B":1.4}[key]
			return s.ship_note
		"S09A": return "온실 경고등이 켜졌다. 기계 도시에는 밤이 왔다."
		"S09B": return "도시와 온실에 어스름한 빛이 남았다."
		"S15A": return "민간선 약탈 중단 약속을 일지에 남겼다."
		"S04A","S04C": return "규소 파동을 기록했다. 수정 산맥에 닿으면 다시 대조할 수 있다."
		"S14C","S02C","S09C","S15C","S05C","S29A": return "기록을 항해 일지에 보관했다."
	return ""
