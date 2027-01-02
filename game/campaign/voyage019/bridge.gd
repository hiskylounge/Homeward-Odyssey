extends "res://campaign/voyage019/pilot.gd"
const Model19=preload("res://campaign/voyage019/voyage.gd")
const Stage19=preload("res://campaign/voyage019/course.gd")
const Words=preload("res://campaign/voyage019/encounters.gd")
var reading=false
var read_clock=0.
var page_time=0.

func _init():
	super()
	edition="v0.19"
	save_root="user://voyage019"
	model_type=Model19
	schema=19

func begin():
	# Reproduce the available destinations of both earlier personal playtests.
	if not m and fixed_seed<0:
		fixed_seed=randi()
		var chart=Model19.new(fixed_seed).s.chart
		while not (1 in chart[2] and 2 in chart[2] and 31 in chart[3] and 32 in chart[3]):
			fixed_seed+=1
			chart=Model19.new(fixed_seed).s.chart
		super()
		fixed_seed=-1
	else: super()

func warp_seconds():
	match m.s.transit:
		"eclipse": return 3.25
		"storm": return 2.65
		"lab_run": return 1.25+m.s.lab_delay
		"": return V.WARP_SECONDS+m.s.drive_delay
	return super()

func stamp(input):
	super(input)
	var r=store.times.back()
	r.screen="source" if reading else "play"
	r.source_sec=snappedf(read_clock,.01)
	if course and m.event:
		r.course=course.mission
		r.hull_spent=course.spent
		r.boosts=course.boosts
		r.transit=m.s.transit
		r.passed=course.passed
	if m.phase=="route": r.observations=m.offers.map(func(i):return Words.OBSERVE[i])

func enter(old=""):
	reading=false
	read_clock=0.
	page_time=0.
	super(old)
	if m.phase=="result": busy=.78
	if m.phase=="warp" and m.s.transit=="storm" and fx and not quiet:
		if not fx.bank.has("alarm"): fx.bank.alarm=fx.synthesize("alarm")
		fx.stream=fx.bank.alarm
		fx.play()

func set_course():
	if not m.event:
		super()
		return
	presses=0
	course=Stage19.new(m)
	course.start()
	warmup=1.65 if m.is_ring else 1.45
	cue=false

func readable():
	return layer=="play" and m and m.phase in ["signal","approach","decision","result"]

func _input(ev):
	if readable() and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_R:
		reading=not reading
		page=display()
		return
	super(ev)

func display():
	m.original=reading
	var content=m.page()
	m.original=false
	return content

func resume_play():
	super()
	if readable(): page=display()

func _process(dt):
	if layer=="play":
		page_time+=dt
		if reading: read_clock+=dt
	super(dt)
	if layer=="play" and course and m.event and course.spent and m.s.hull:
		# Persist once, even when the player exits before finishing the flight.
		if m.push(Model19.SHIELD):
			persist()
			play("done")

func footer():
	super()
	if readable():
		fit(1100,1025,"R   게임 대사" if reading else "R   원문 보기",24,360,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)

func home_page():
	box(0,255,1920,360,Color("020f2069"))
	middle(306,"HOMEWARD  ODYSSEY",83,ICE,1540)
	middle(438,"회중시계 속 그 집으로",36,MINT)
	middle(535,"프롤로그에서 원형체 연구소까지     /     여섯 항해",25,ICE)
	if m: middle(606,"지난 항해    %d / 6    ·    "%m.s.visits+("불시착 지점" if not m.event else V.CHART[m.event][0]),25,GOLD)
	for i in page[2].size(): button(i,520,969-(page[2].size()-i)*96,880,84,page[2][i])

func system_readout():
	var parts=[]
	if m.s.hull: parts.append("선체 보강  1회")
	if m.s.calibration: parts.append("항로 보정  %d회"%m.s.calibration)
	if m.s.cooling: parts.append("냉각 결정")
	if m.s.drop: parts.append("격납고  ·  은빛 방울")
	if m.s.delay_next: parts.append("우회 예정" if m.s.delay_reason!="정전기 측정 중" else "측정 중")
	if m.s.pending.has("S01") or m.s.pending.has("S07"): parts.append("안전 항로")
	if m.s.pending.has("S02"): parts.append("폭풍 우회선")
	return "     /     ".join(parts)

func destination():
	label_on_glass(344,"어디로 갈까?",51)
	var status=system_readout()
	if status: label_on_glass(463,status,26,GOLD)
	panel(286,552,1348,424,Color("052136f6"))
	fit(337,581,m.s.news,28,1228,ICE)
	fit(337,632,"창밖 관측     ·     행성을 고르면 바로 출발한다",24,1220,MINT,true)
	for i in 2:
		var id=m.offers[i]
		var place=V.CHART[id][0]
		if m.s.gear==1: place+="     ·     "+str((id*7+1)%12+1)+"시 방향"
		button(i,313,684+i*135,1294,121,place,Words.OBSERVE[id],hue(id))
	if m.s.drop: sprite(DROP,1618,412+5*sin(age*2),100,119,.87)

func window_frame():
	super()
	if not window.visible or not m or layer!="play" or m.phase!="warp": return
	var travel=transition/warp_seconds()
	match m.s.transit:
		"": travel*=.48 if m.s.planned else 1.
		"echo": travel=.48
		"ring","storm","eclipse": travel=-1.
		"resume": travel=.48+travel*.52
	window.material.set_shader_parameter("travel",travel)

func travel():
	if m.phase=="arrival":
		label_on_glass(390,V.CHART[m.event][0]+"에 도착했다",46)
		middle(735,"궤도 진입  "+"·".repeat(1+int(transition*3)%3),28,MINT)
		return
	var t=clampf(transition/warp_seconds(),0.,1.)
	match m.s.transit:
		"eclipse":
			var strength=sin(PI*t)
			box(0,98,1920,909,Color("020917",.57*strength))
			var center=Vector2(959,490)
			glow(center,39*strength,GOLD)
			for j in 2:
				var pt=center+Vector2((1.-2*j)*(t-.5)*938.,(j-.5)*70.)
				draw_circle(pt,106-j*9,Color("061025",strength))
				ring(pt.x,pt.y,106-j*9,Color(AMBER,.65*strength),2.)
			label_on_glass(727,"두 위성이 겹치자, 잠깐 밤이 찾아왔다.",32)
		"storm":
			for i in 14: flow(279,335.+i*26,1350,VIOLET,2.8+i*.07)
			label_on_glass(356,"자기 폭풍",51,GOLD)
			label_on_glass(672,"전류가 배를 밀어낸다. 푸른 틈을 따라가자.",32)
		"lab_run": label_on_glass(675,m.s.ship_note,31)
		"":
			var reason=m.s.delay_reason if m.s.drive_delay else m.s.rescue_note
			if reason: label_on_glass(575,reason,27,AMBER)
			panel(609,714,702,98,Color("041422dd"),Color("284863"),14)
			middle(735,V.CHART[m.event][0]+"  방면",32,ICE)
			box(663,794,594,5,Color("43617b"))
			box(663,794,594*t,5,MINT)
		_: super()
	if m.s.drop and m.s.transit!="echo":
		sprite(DROP,1484+29*sin(age),505+8*cos(2*age),100,117,.9)

func flow(x,y,w,col,speed):
	if course:
		super(x,y,w,col,speed)
		return
	var pts=PackedVector2Array()
	for j in 90:
		var k=j/89.
		pts.append(Vector2(x+k*w,y+23*sin(k*19+age*speed)+12*cos(k*7+age*2)))
	draw_polyline(pts,Color(col,.61),3.,true)

func dialogue():
	if not readable():
		super()
		return
	var heading=page[0]
	var rows=page[2].size()
	var choice=m.phase=="decision" and rows>1 and not reading
	var stride=104 if choice else 91
	var head=966-rows*stride
	var top=head-(269 if reading or (m.phase in ["signal","approach"] and m.s.gear==0) else 235)
	if m.phase=="result": top=head-284
	var zoom=minf(1.,(top-129.)/348.)
	var half=618.*zoom
	var cy=(top+96)*.5
	panel(954-half,cy-175*zoom-6,2*half+12,350*zoom+12,Color("09192af5"),Color("5593a4"),14)
	draw_set_transform(Vector2(960,cy),0.,Vector2.ONE*zoom)
	var prev_time=timer
	timer=page_time
	tableau(m.event,m.s.answer if m.phase=="result" else -1,m.phase in ["decision","result"])
	timer=prev_time
	details()
	draw_set_transform(Vector2.ZERO)
	panel(265,top,1390,982-top,Color("051e32f8"))
	fit(311,top+16,heading,29,964,MINT,true)
	var label="원문" if reading else {"signal":"첫 교신" if "번역기" in heading else "도착","decision":"현장","result":"선택의 결과","approach":"다시 접근"}[m.phase]
	fit(1320,top+19,label,23,277,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	if m.phase=="result":
		var picked=m.story.choices[m.s.answer].label if reading else m.s.history.back().choice
		fit(311,top+68,picked,26,1285,BLUE)
		var end=para(311,top+118,page[1],31,1286,ICE)
		if end>top+224: overflow.append(heading)
		if m.s.report: fit(311,top+225,m.s.report,26,1294,GOLD,true)
	else:
		var end=para(311,top+66,page[1],28 if reading else 30,1288,ICE)
		if end>head: overflow.append(heading)
	for i in rows:
		var tag=""
		if m.phase in ["signal","approach"] and m.story.ways and i<2:
			tag=m.story.ways[i].tag.get_slice("·",0)+"    /    "
		var hint=Words.COSTS[m.event][i] if choice else ""
		button(i,293,head+i*stride,1334,stride-9,tag+page[2][i],hint)

func details():
	var a=m.s.answer if m.phase=="result" else -1
	match m.event:
		1:
			if a==0:
				for j in 2:
					var p=Vector2(186+j*181,61-j*119)
					draw_circle(p,18,DARK)
					if fmod(page_time,.87)<.37: glow(p,9.,RED)
				if page_time>.27: draw_circle(Vector2(-128,-90),32.,DARK)
		4:
			if a==-1:
				var y=-106.+8.*sin(landscape_time*7.)
				box(-95,-174,38,y+174,STEEL)
				draw_colored_polygon(PackedVector2Array([Vector2(-105,y),Vector2(-48,y),Vector2(-72,y+37)]),ICE)
		5:
			if m.phase=="decision":
				for j in 4: ring(0,-29,91.+j*15+beat_offset(),Color(ICE,.42-.08*j),2.)
		7:
			if a<0:
				var x=-42.+beat_offset()
				draw_line(Vector2(x,-62),Vector2(x+11,-105),GOLD,4.,true)
				glow(Vector2(x+11,-105),6,AMBER)
		15:
			if a<0:
				for i in 5:
					var pt=Vector2(136+i*79,41)
					var start=Vector2(-20,-18)
					draw_line(start,pt,Color(AMBER,.38),2.)
					glow(start.lerp(pt,fposmod(age*.71+i*.15,1.)),4,GOLD)
			elif a==2: box(-618,-174,1236,348,Color(DARK,.77*smoothstep(.33,2.,page_time)))
		17:
			if a==1: shard(39+22*clampf(page_time,0,3),114,42.+11*sin(page_time*4.),MINT)
		21:
			if a==0: draw_dashed_line(Vector2(-34,-54),Vector2(164,-81),MINT,3.,9.)

func beat_offset():
	return sin(landscape_time*4.)*5.

func journal():
	super()
	var benefit=m.s.book[index].get("benefit","")
	if benefit: fit(293,715,benefit,25,1299,GOLD,true)

func review():
	panel(174,117,1572,877)
	fit(228,146,"여섯 번의 항해",42,944,ICE,true)
	fit(228,217,m.s.book.back().body,27,1388,MINT)
	for j in 6:
		var r=m.s.history[j]
		var y=278+66*j
		fit(238,y,"%02d   "%(j+1)+V.CHART[r.place][0],27,285,hue(r.place),true)
		fit(536,y,r.body,26,1157,ICE)
	var names=[]
	for z in m.s.interruptions:
		var title={"echo":"환청","eclipse":"위성의 그림자","ring":"별고리","storm":"자기 폭풍"}[z.kind]
		names.append("%d회 "%z.leg+title+(" 우회" if z.get("detour",false) else ""))
	if m.s.blocked: names.append("등대 동력 셀로 충돌 방어")
	if m.s.drop: names.append("격납고의 은빛 방울")
	fit(233,686,"     ·     ".join(names),27,1455,GOLD,true)
	var traits=[]
	for j in 5: traits.append(V.TRAITS[j]+"  "+str(m.s.v[j]))
	fit(233,756,"      ".join(traits)+"        오르와 나눈 신호  "+str(m.s.bond),27,1411,MINT)
	for i in 2: button(i,224+i*744,857,715,88,page[2][i])
