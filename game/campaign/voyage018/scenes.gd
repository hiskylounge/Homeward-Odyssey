extends "res://campaign/voyage018/tableau.gd"
var presses=0
const STONES=[
	preload("res://assets/flight/M01.png"),preload("res://assets/flight/M02.png"),
	preload("res://assets/flight/M03.png"),preload("res://assets/flight/M04.png")
]

func travel():
	var region=m.s.transit
	if region=="echo":
		var strength=smoothstep(0.,1.1,transition)*(1.-smoothstep(3.52,4.6,transition))
		var protected=m.s.gear==2
		box(0,0,1920,1010,Color("010715",strength*(.53 if protected else .95)))
		for i in 3:
			var outline=PackedVector2Array()
			for j in 186:
				var a=j/185.
				var wave=sin(a*39.+transition*3.+i*.65)*sin(PI*a)*cos(a*12.+transition*2.)
				outline.append(Vector2(497+5*j,500+wave*strength*(19 if protected else 85)))
			draw_polyline(outline,Color(MINT if protected else BLUE,strength*(.49-.10*i)),2.,true)
		middle(665,"수신기는 꺼져 있다.",32,Color(ICE,strength))
		middle(733,"저항기에서 불빛이 켜지자 소리가 잦아든다." if protected else "귓속에서 무언가 울린다.",27,Color(MINT,strength))
	elif region=="ring":
		for i in 25:
			var z=fposmod(i*.26+transition*.43,1.)
			var x=960+cos(i*7.37)*z*z*1060
			var y=530+sin(i*7.37)*z*z*550
			var size=20.+z*z*263.
			sprite(STONES[i%4],x-size*.5,y-size*.5,size,size,z)
		label_on_glass(346,"충돌 경보",47,RED)
		panel(400,692,1120,162,Color("101929ed"),Color("a46852"))
		middle(712,"워프가 풀렸다. 별고리 한가운데다.",37)
		middle(782,"다가오는 암석 사이로 빠져나가자.",28,GOLD)
	elif region=="resume":
		label_on_glass(680,V.CHART[m.event][0]+" 방면으로 항해를 계속한다",32)
	else: super()

func guide_label():
	if m.s.guide=="S07":
		return "수송선 선장   “고맙습니다. 안전한 길을 표시했습니다.”" if m.s.cargo=="A" else "수송선의 지도   ·   안전 통로와 위험 구간 표시"
	if m.s.guide=="S01": return "유랑선 선장   “등대 덕에 살았습니다. 앞쪽 암초를 조심하세요.”"
	if m.s.guide=="S02": return "관측 드론의 비콘   ·   폭풍 우회선"
	return ""

func action_view():
	if not m.is_ring:
		super()
		if m.s.guide:
			panel(435,265,1050,68)
			middle(276,guide_label(),25,MINT,1010)
			var x=course.gate_x()
			if x>course.X:
				draw_dashed_line(Vector2(course.X,course.y),Vector2(x,course.target),MINT,6.,17.)
				if x-course.X<355: middle(855,"곧 통과   ·   표시된 높이를 유지한다",27,GOLD)
		return
	var c=course
	field(false,true)
	for j in 96:
		var dx=fposmod(2351.+j*101.4-c.time*(30+j%17*5),2070.)-60
		var dy=151.+(j*293)%872
		var w=29+j%8*7
		sprite(STONES[j%4],dx,dy,w,w,.23)
	for edge in [c.MIN_Y-29,c.MAX_Y+29]:
		draw_dashed_line(Vector2(0,edge),Vector2(1920,edge),Color(RED,.79),3.,21.)
	var previous=Vector2(c.X,c.y)
	for i in c.WINDOWS.size():
		var gate=c.WINDOWS[i]
		var x=c.X+(gate[0]-c.time)*c.SPEED
		if x < -210. or x>2120.: continue
		var y=gate[1]
		for side in [-1,1]:
			var bound=y+side*c.radius
			for j in 4:
				var size=246.+42*(j%2)
				var cy=bound+side*(size*.44+j*159.)
				sprite(STONES[(i+j+(1 if side>0 else 0))%4],x-size*.5,cy-size*.5,size,size)
			draw_line(Vector2(x-71,bound),Vector2(x+71,bound),GOLD,5,true)
			glow(Vector2(x-71,bound),6,GOLD)
		if i>=c.passed:
			var at=Vector2(x,y)
			draw_dashed_line(previous,at,MINT if m.s.guide else Color("afe3fd98"),5. if m.s.guide else 2.,14.)
			ring(x,y,31,MINT,3)
			draw_circle(at,7,MINT)
			previous=at
			if m.s.guide and i==c.passed and x-c.X<435.: ring(x,y,43+sin(c.time*5)*3,GOLD,4.)
	ship(c.X,c.y,158,clampf(c.vy/1100.,-.29,.28))
	box(0,107,1920,88,Color("07192df9"))
	fit(67,126,"FLAPPY     /     별고리 탈출     ·     "+V.CHART[m.event][0]+" 방면",31,982,ICE,true)
	fit(1080,128,("느리게    " if m.s.slow else "")+"통과   %d / 3"%c.passed,29,759,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	box(0,193,1920*c.time/6.6,5,GOLD)
	if m.s.guide:
		panel(433,888,1054,75)
		middle(903,guide_label(),27,MINT,994)
	if warmup>0:
		label_on_glass(388,"암석 사이의 빛을 따라간다",37)
		label_on_glass(552,"Space 또는 클릭으로 상승   ·   놓으면 하강",29,MINT)

func dialogue():
	if layer!="play" or m.phase not in ["signal","approach","decision","result"]:
		super()
		return
	var rows=page[2].size()
	var head=962-rows*92
	var top=head-269
	var art_y=(top+100)*.5
	var scale_factor=minf(1.,(top-126.)/348.)
	var w=1236*scale_factor
	panel(960-w*.5-6,art_y-175*scale_factor-6,w+12,350*scale_factor+12,Color("09192af5"),Color("5593a4"),14)
	draw_set_transform(Vector2(960,art_y),0.,Vector2.ONE*scale_factor)
	tableau(m.event,m.s.answer if m.phase=="result" else -1,m.phase in ["decision","result"])
	draw_set_transform(Vector2.ZERO)
	panel(301,top,1318,985-top,Color("052136f7"))
	fit(350,top+22,page[0],29,1154,MINT,true)
	if m.phase=="result":
		fit(350,top+77,m.s.history.back().choice,27,1216,GOLD)
		var end=para(350,top+132,page[1],32,1210,ICE)
		if end>head: overflow.append(page[0])
	else:
		var end=para(350,top+73,page[1],29,1210,ICE)
		if m.s.gear==0 and m.phase=="signal" and m.event in [7,14,17,20,21]:
			var captions={7:"유랑 기계 수송선  /  구조 요청",14:"은빛 수호자  /  궤도 방어",17:"기계 유닛  /  파트너 대기 중",20:"충전기  /  예비 팩 연결",21:"조난선  /  구조 대기 중"}
			fit(350,top+208,"번역기     "+captions[m.event],24,1190,GOLD)
		if end>head: overflow.append(page[0])
	for i in rows:
		var tag=""
		if m.phase in ["signal","approach"] and m.story.ways and i<2: tag=m.story.ways[i].tag.get_slice("·",0)+"    /    "
		button(i,327,head+i*92,1266,80,tag+page[2][i])

func journal():
	var note=m.s.book[index]
	panel(228,157,1464,787)
	fit(293,213,"항해 일지    /    %02d  ·  %02d"%[index+1,m.s.book.size()],30,1222,MINT,true)
	fit(293,323,note.title,46,1230,ICE,true)
	var end=para(293,437,note.body,32,1300,DIM)
	if end>767: overflow.append(note.title)
	for i in 3: button(i,291+i*451,785,430,90,["이전 기록","다음 기록","일지 닫기"][i])

func review():
	super()
	fit(280,713,"항해 중     /     %s     ·     %s"%["저항기로 누그러진 환청" if m.s.gear==2 else "꺼진 수신기와 환청","별고리 우회" if m.s.interruptions.back().detour else "별고리 통과"],25,1308,MINT)
