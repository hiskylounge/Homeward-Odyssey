extends "res://campaign/voyage6/cockpit.gd"

func detail():
	var goal=helm.actual_goal()
	var off=helm.offset()
	var pt=goal+off
	var globe=helm.end+off
	var h=helm
	if h.leg in [3,5,6]:
		for n in h.rocks.size():
			var r=h.rocks[n]
			var a=h.debris(r)+off
			if a.x>-160 and a.x<2080: asteroid(a,r[2],n+1)
	if h.leg==6 and m.phase=="flight" and m.has_path():
		var line=PackedVector2Array()
		for j in 81: line.append(off+Vector2(310+50*j,369+22*sin(j*.17)))
		draw_polyline(line,Color(MINT,.49),3,true)
		for j in 14:
			var a=line[5*j+1]
			if a.x>0 and a.x<1920:
				draw_polyline(PackedVector2Array([a+Vector2(-9,-9),a,a+Vector2(-9,9)]),MINT,4,true)
		var x=off.x+3315
		if x<1870 and x>0: beacon(Vector2(x,off.y+356),MINT,"안전선",69)
	if h.leg==4 and globe.x<2270: station(globe+Vector2(-15,-60))
	if h.leg==5 and m.phase=="flight" and not m.s.harbor and pt.x<2290: station(pt)
	if h.leg==3 and m.phase=="flight" and not m.s.chair and pt.x<2290: station(pt)
	if m.phase=="lab":
		station(pt)
		beacon(pt,MINT,"연구소",135)
		# Let the pilot see the lights change while leaving the satellite.
		var state=m.s.history.back().result
		if state!="pass" and globe.x>-220:
			var live=0 if state=="patrol" else (4 if state=="B" else 50)
			for n in 50:
				var pos=globe+Vector2(n%10*28-140,floor(n/10.)*26-65)
				draw_circle(pos,10,Color("142438"))
				if n<live or h.time<.35+n*.014: glow(pos,5,MINT)
				else: draw_circle(pos,5,Color("415367"))
	elif m.phase=="flight":
		if h.leg==6:
			for j in [-1,1]:
				var pos=globe+Vector2(-145,275*j)
				beacon(pos,GOLD if j<0 else MINT,"외곽  ·  경비 항로" if j<0 else "저공  ·  폐기장",99)
		else:
			if goal.x==h.end.x: halo(pt.x,pt.y,249,HUES[h.leg])
			if pt.x<2180: beacon(pt,MINT,h.label(),99)
	elif m.phase in V.ORBIT:
		if h.leg==5:
			sprite(TOW,globe.x-170,globe.y-51+sin(age*3)*9,352,164)
			glow(globe+Vector2(-52,30),7+sin(age*6)*4,GOLD)
		if h.leg==1:
			for j in 4: ring(globe.x,globe.y,35+26*j+sin(age*2.3)*12,LILAC,4)
		if h.leg==3:
			sprite(DRONE,globe.x-161,globe.y-70,300,160)
		if h.leg in [2,6]:
			station(globe+Vector2(39,-56))
			if h.leg==6:
				var a=globe+Vector2(-154,55)
				sprite(TOW,a.x-115,a.y-63,238,108)
				if not m.s.outer or m.s.examined:
					draw_line(a,globe+Vector2(53,129),GOLD,4,true)
					for k in 10: glow(globe+Vector2(53+k%5*28,129+floor(k/5.)*23),5,MINT)
		draw_line(pt-Vector2(0,190),pt+Vector2(0,148),Color(MINT,.42),3)
		text(pt.x-76,pt.y-230,"통과  ›",27,MINT)
	elif m.phase=="pull":
		var tug=h.p+off
		# When climbing near the bottom of the viewport, keep the cable visible.
		var tail=tug-Vector2.from_angle(h.face)*233+Vector2(0,36)
		if tail.y>797:
			var lift=smoothstep(797.,885.,tail.y)
			tail=tail.lerp(tug+Vector2(-243,0),lift)
		draw_line(tail,tug,GOLD,6,true)
		sprite(TOW,tail.x-123,tail.y-55,256,118)
		beacon(pt,MINT,"폭풍 밖",111)
	elif m.phase=="hook":
		sprite(TOW,pt.x-170,pt.y+12,365,170)
		beacon(pt,GOLD,"견인 고리",85)
	elif m.phase=="divert":
		for j in 2:
			var a=off+h.p-Vector2.from_angle(h.face)*(355+140*j)+Vector2(0,61-123*j)
			sprite(DRONE,a.x-91,a.y-48,183,96)
		beacon(pt,GOLD,"유인 신호",86)
	elif m.phase=="trace":
		draw_line(off+h.end+Vector2(-320,-230),pt,GOLD,5,true)
		beacon(pt,MINT,"전력 수신처",90)
	else: beacon(pt,LILAC,"파형 기록",90)
	if not m.phase in V.ORBIT:
		var edge=Vector2(clampf(pt.x,101,1805),clampf(pt.y,287,819))
		if edge.distance_to(pt)>34:
			var a=(pt-edge).normalized()
			draw_colored_polygon(PackedVector2Array([edge+a*24,edge-a*11+a.orthogonal()*14,edge-a*11-a.orthogonal()*14]),GOLD)

func pilot_view():
	var h=helm
	var pos=h.p+h.offset()
	if h.trail.size()>1:
		for n in range(1,h.trail.size()):
			draw_line(h.trail[n-1]+h.offset(),h.trail[n]+h.offset(),Color(MINT,.4*n/h.trail.size()),1+.23*n,true)
	var delta=h.actual_goal()-h.p
	if m.s.gear==1 and m.phase=="flight":
		var d=delta.normalized()
		ring(pos.x,pos.y,119,Color(GOLD,.48),2)
		draw_line(pos+d*104,pos+d*156,GOLD,5,true)
		var edge=pos+d*165
		draw_colored_polygon(PackedVector2Array([edge+d*7,edge-d*18+d.orthogonal()*11,edge-d*18-d.orthogonal()*11]),GOLD)
		draw_dashed_line(edge+d*20,h.actual_goal()+h.offset(),Color(GOLD,.35),2,16)
	ship(pos.x,pos.y,211,h.face)
	if h.flashing>0.0: ring(pos.x,pos.y,109,Color(RED,minf(1.,h.flashing)),5)
	if h.motor: glow(pos-Vector2.from_angle(h.face)*85,9+sin(age*26)*2,MINT)

func direction():
	if m.phase in V.ORBIT:
		var e=m.encounter()
		box(51,691,1818,278,Color("061729f5"),Color("467585"))
		fit(91,719,e[0],35,1660,ICE,true)
		var detail_line="여기서 개입하거나, 오른쪽으로 계속 날아갈 수 있다."
		match m.s.leg:
			1: detail_line="드릴이 닿을 때마다 협곡 아래에서 보랏빛 파동이 번진다."
			2: detail_line="“돌아오는 길에 제 짝을 못 보셨어요?”" if m.s.gear==0 else "오르가 오래된 수색 기록을 발견했다."
			3: detail_line="수호자   “여긴 잠든 이들의 땅입니다. 저들을 밖으로 유인해 주세요.”" if m.s.gear==0 else "오르가 유적 반대편을 가리킨다. 우리의 신호로 시선을 돌릴 수 있다."
			4: detail_line="“다음 열차는 두 분이 모두 타시면 출발합니다.” 비어 있는 의자 둘이 서로를 바라본다." if m.s.echo else "승강장에 의자 두 개만 남았다. 지나가며 방송을 들을 수 있다."
			5: detail_line="선장  “선교 아래의 고리를 걸어 주세요. 가라앉고 있어요!”" if m.s.gear==0 else "기울어진 선교 밑으로 견인 고리가 드러난다. 오르가 줄을 꺼낸다."
			6:
				if m.s.outer and not m.s.examined: detail_line="“수배선이 보입니까?” 선박에서 폐기장으로 전선 한 가닥이 이어져 있다."
				else: detail_line="전선을 따라가니 구형 드론 50기가 보인다. 해적선에서 전력을 나눠 주고 있다."
		fit(93,784,detail_line,27,1670,DIM)
		if e[1]: control(0,Rect2(86,855,608,82),e[1],KEYS[0],28)
		if e[2]: control(1,Rect2(715,855,634,82),e[2],KEYS[1],28)
		control(V.BYPASS,Rect2(1371,855,452,82),"그대로 지나간다",KEYS[2],28)
		return
	var target=helm.actual_goal()
	var title=helm.label()
	if m.phase=="flight" and title==V.PLACES[m.s.leg]:
		title=["","협곡이 있는 행성으로 접근","농장이 보이는 행성으로 접근","잔해를 피해 위성으로 접근","무인 승강장을 지나 항구로","항구 너머 모래 행성으로 접근",""][m.s.leg]
	var dist=helm.p.distance_to(target)
	if m.s.leg==6 and m.phase=="flight": title="위쪽 외곽 또는 아래쪽 저공 진입"
	box(0,95,1920,94,Color("061528da"))
	fit(67,115,title,32,970,ICE,true)
	var dir=target-helm.p
	var clock=posmod(roundi(dir.angle()*6/PI)+3,12)
	var bearing="나침반   %d시 방향      "%(clock if clock!=0 else 12) if m.s.gear==1 and m.phase=="flight" else ""
	fit(1040,119,bearing+"거리  %d    ·    속도  %d"%[roundi(dist),roundi(helm.velocity.length())],26,793,GOLD,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var line=""
	if m.phase=="flight":
		match m.s.leg:
			1:
				if helm.distance<500: line="방향키 또는 왼쪽 마우스를 누르고 이동하세요.  Shift를 누르면 가속합니다."
				elif helm.p.x<1530: line=["오르  “집을 찾는 거지? 먼저 저 바위 행성을 지나자.”","노란 바늘이 다음 행성을 가리킨다. 기수를 돌려 바늘을 따라가자.","저항기를 켜자 귀를 긁던 소리가 줄었다. 별이 보인다."][m.s.gear]
				else: line="초침이 한 번 가는 사이 손목 안쪽은 두 번 뛰었다. 계기판은 정상이다."
			2:
				if helm.p.x>1270: line="유리창 너머로 여름빛이 번진다. 내 그림자가 반 박자 늦게 따라온다."
			3:
				if m.s.chair: line="떠다니는 바위를 피해 위성을 향한다. 부딪히면 잠시 속도가 줄어든다."
			4: line="한참을 날아도 엔진 소리뿐이다. 앞쪽에 불 하나가 들어온다."
			5:
				if not m.s.harbor: line="아크-벨 앞 잔해 지대. 파편이 갈라지자 생각보다 손이 먼저 움직였다."
				else: line="항구 안내  “태양계 변경 관문은 잠겨 있습니다. 모래 행성을 지나 원형체 연구소로 가세요.”"
			6:
				if m.has_path(): line="선장의 안전선  ·  아래쪽 초록 표시를 따라가면 잔해를 피할 수 있다."
				else: line="폐기 위성으로 가는 길이 갈라진다. 위쪽은 경비 항로, 아래쪽은 저공 진입로다."
		if helm.turbulence()>.29: line="이명이 커진다. 조종간이 조금씩 밀려난다." if m.s.gear!=0 else "오르   “공명이야. 살짝 반대쪽으로 틀어 봐.”"
		elif helm.turbulence()>.025 and m.s.gear==2: line="저항기가 떨린다. 공명이 약해지며 기체가 안정을 되찾는다."
	elif m.phase=="lab":
		line="항구에서 들은 그 연구소다. 흰 표지까지 직접 접근한다."
	else:
		control(V.BYPASS,Rect2(1448,881,399,80),"중단하고 떠난다","X",27)
		line={"pull":"고리가 걸렸다. 줄을 당겨 위쪽 출구로 견인한다.","hook":"수송선이 기운다. 직접 다가가 기체 중심을 주황색 원에 맞춘다.","scan":"바늘처럼 떨리는 보랏빛 고리에 접근한다.","divert":"두 척이 쫓아온다. 유적에서 먼 쪽의 고리까지 유인한다.","trace":"노란 전선을 따라가 전력이 어디로 가는지 확인한다."}.get(m.phase,"")
	if tip_time>0 and tip: line=tip
	if helm.flashing>0.6: line="파편 접촉   ·   잠시 감속"
	if line:
		var w=1294 if m.phase not in ["flight","lab"] else 1784
		box(62,881,w,80,Color("081829ed"))
		box(62,881,5,80,GOLD if tip_time>0 else MINT)
		fit(91,899,line,28,w-48,ICE)
