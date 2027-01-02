extends "res://campaign/voyage018/bridge.gd"
## A separate visual language for each approach. The ship's centre is the hit point.
const AMBER=Color("ffba73")
const VIOLET=Color("bdadff")

func route_rock(pt,size,index,alpha=1.):
	sprite(STONES[index%4],pt.x-size*.5,pt.y-size*.5,size,size,alpha)

func flow(x,y,w,hue,speed):
	var points=PackedVector2Array()
	for j in 81:
		var px=j/80.
		points.append(Vector2(x+w*px,y+sin(px*18.+course.time*speed)*15.+sin(px*35.-course.time*1.7)*6.))
	draw_polyline(points,hue,3.,true)

func poles(at,c,i):
	var col=AMBER if c.mission in ["reef","ring"] else BLUE
	var x=at.x
	for side in [-1,1]:
		var bound=at.y+side*c.radius
		match c.mission:
			"reef","ring":
				for j in 4:
					var pt=Vector2(x+sin(j)*31.,bound+side*(91.+j*141.))
					route_rock(pt,238+j%2*30,j+i+(1 if side>0 else 0))
				if c.mission=="reef":
					for j in 3: shard(x+35.-j*37.,bound+side*86.,side*68.,STEEL)
			"guard":
				var start=Vector2(x,bound+side*430.)
				draw_line(start,Vector2(x,bound),Color(RED,.20),42,true)
				draw_line(start,Vector2(x,bound),RED,7,true)
				sprite(DRONE,x-83,bound+side*48-42,166,84)
			"cloud","storm":
				for k in 2:
					var bolt=PackedVector2Array()
					for j in 14:
						bolt.append(Vector2(x+sin(j*81+floor(c.time*12)+i*4+k)*37.,bound+side*j*34))
					draw_polyline(bolt,Color(VIOLET,.19),13.,true)
					draw_polyline(bolt,Color(ICE,.84),2.,true)
			"mirror":
				var point=Vector2(x,bound+side*46)
				draw_line(point+Vector2(0,side*340.),point,Color(GOLD,.42),28.,true)
				draw_line(point-Vector2(76,-26),point+Vector2(76,-26),STEEL,28.,true)
				draw_line(point-Vector2(76,-26),point+Vector2(76,-26),ICE,9.,true)
			"survey":
				for j in 4:
					draw_arc(at,c.radius+18.*j,side*PI*.5-.42,side*PI*.5+.42,30,Color(MINT,.9-j*.18),6.,true)
			"tow":
				if side>0:
					draw_line(at,Vector2(x,bound+52),GOLD,7.,true)
					sprite(TOW,x-188,bound-3,376,171)
		draw_line(Vector2(x-62,bound),Vector2(x+62,bound),col,5,true)
		glow(Vector2(x-59,bound),5,col)
	if c.mission=="mirror" and i<c.passed:
		draw_line(at,at+Vector2(-355,-248),GOLD,8,true)
		glow(at,36,GOLD)
	if c.mission=="tow": ring(x,at.y,64,AMBER,7)
	if i>=c.passed:
		ring(x,at.y,31,MINT,3.)
		draw_circle(at,8.,MINT)
		if i==c.passed and x>c.X and x-c.X<425 and c.boosts: ring(x,at.y,54.+sin(age*6.)*6.,GOLD,4.)

func flight_scene(c):
	var theme={"survey":"34203f","cloud":"262a51","storm":"382459","reef":"142138","ring":"102032","guard":"40192d","tow":"69331f","mirror":"833b13"}[c.mission]
	box(0,170,1920,815,Color(Color(theme),.52))
	if c.mission in ["reef","ring"]:
		for j in 63:
			var pt=Vector2(fposmod(2311.+j*151.-c.time*(31+j%12*7),2077.)-72,135.+j*271%850)
			route_rock(pt,27+j%9*7,j,.24)
		if c.mission=="reef":
			box(1632,315,62,578,Color("132135"),STEEL)
			glow(Vector2(1662,306),31,GOLD)
			draw_line(Vector2(1662,306),Vector2(986,360+sin(c.time*2)*148),Color(GOLD,.18),33,true)
	elif c.mission in ["cloud","storm","survey"]:
		for j in 19:
			flow(0,182.+40.*j,1920.,Color(MINT if c.mission=="survey" else VIOLET,.15),j%4-2.)
		if c.mission=="cloud":
			for j in 83:
				var pt=Vector2(fposmod(j*173.-c.time*546.,2020.),190+j*47%677)
				draw_line(pt,pt+Vector2(-42,35),Color(ICE,.45),2.,true)
		if absf(c.gust)>32:
			for j in 5:
				var pt=Vector2(67,296+j*116+sin(c.time*4)*11)
				var d=signf(c.gust)
				draw_polyline(PackedVector2Array([pt-Vector2(15,0),pt+Vector2(0,d*18.),pt+Vector2(15,0)]),BLUE,5,true)
	elif c.mission=="tow":
		for j in 62:
			var x=fposmod(2700.+j*161.-c.time*(450+j*6),2090.)-80.
			draw_line(Vector2(x,331.+j*43%590),Vector2(x+110.,345.+j*43%590),Color(GOLD,.3),3.,true)
	elif c.mission=="guard":
		for j in 4: sprite(TOW,1170+j*156-c.time*35,237+j*53,232,111,.32)
	elif c.mission=="mirror": glow(Vector2(1610,330),80,Color(GOLD,.49))
	for edge in [c.MIN_Y-12,c.MAX_Y+12]:
		draw_dashed_line(Vector2(0,edge),Vector2(1920,edge),Color(RED,.75),3.,21.)
	var here=Vector2(c.X,c.y)
	var prev=here
	for j in c.gates.size():
		var pt=c.gate_pos(j)
		if pt.x < -226 or pt.x>2150: continue
		poles(pt,c,j)
		if j>=c.passed:
			draw_dashed_line(prev,pt,MINT if c.boosts else Color(ICE,.58),4. if c.boosts else 2.,14.)
			prev=pt
	ship(c.X,c.y,160,clampf(c.vy/1000.,-.29,.28))
	glow(here,6.,ICE)
	if c.shield or c.protected_time>0.:
		ring(c.X,c.y,94,MINT if c.shield else AMBER,4.)
		ring(c.X,c.y,101,Color(BLUE,.4),2.)
	if c.protected_time>0.: label_on_glass(309,"등대의 동력 셀이 충격을 흡수했다",30,AMBER)
	var info=[]
	if c.shield: info.append("등대 동력 셀  ·  충돌 1회 방어")
	if c.spent: info.append("등대 동력 셀  ·  방전")
	for src in c.boosts:
		info.append({"보정":"항로 보정  ·  통과 폭 증가","냉각":"추진기 냉각  ·  감속","S07":"수송선의 안전선","S01":"유랑선의 위험 경고","S02":"구조 비콘  ·  전류 우회"}[src])
	if not info: info.append("기체 중앙의 흰 점을 빛나는 틈에 맞춘다")
	middle(908,"      /      ".join(info),28,MINT,1660)
	if warmup>0 and ("S01" in c.boosts or ("S07" in c.boosts and m.s.cargo=="A")):
		label_on_glass(622,"“등대를 밝혀 줘서 고마워요. 앞쪽 암초를 조심해요!”" if "S01" in c.boosts else "“화물까지 무사합니다! 제가 먼저 길을 표시해 둘게요.”",27,AMBER)

func running_scene(c):
	ground(c)
	var col={"dune":AMBER,"ledge":VIOLET,"tower":RED,"pool":BLUE}[c.mission]
	if c.mission=="pool":
		box(0,814,1920,194,Color("13769799"))
		for i in 6: flow(0,825+i*24,1920,Color(ICE,.32),3+i*.9)
	elif c.mission=="dune":
		for j in 57:
			var x=fposmod(2250+j*129.-c.time*(310+j*5),2180.)-120
			draw_line(Vector2(x,310+j*67%491),Vector2(x+65,302+j*67%491),Color(GOLD,.38),3.,true)
	elif c.mission=="tower":
		var x=c.X+(4.59-c.time)*c.SPEED
		box(x-61,783,122,16,STEEL)
		if x>0 and x<1900: fit(x-80,704,"전류 꺼짐",24,172,ICE,true,CENTER)
	for r in c.rocks:
		var x=c.rock_x(r)
		if x < -240 or x>2140: continue
		match c.mission:
			"ledge":
				route_rock(Vector2(x,814-r[1]*.5),r[1]*1.24,1,.93)
				if r[1]>=200 and x>230 and x<1310: fit(x-96,814-r[1]-73,"두 번 점프",26,210,GOLD,true,CENTER)
			"tower":
				for j in 6: draw_line(Vector2(x-45,810),Vector2(x-55+j*19,814-r[1]),RED,6.,true)
			"pool":
				draw_arc(Vector2(x,814),r[2]*.46,PI,TAU,32,col,13.,true)
			"dune":
				for i in 9: draw_circle(Vector2(x+i*11-44,810-r[1]*sin(i*PI/8)),8,AMBER)
	var finish=c.X+(c.duration-c.time)*c.SPEED
	if finish<2090:
		if m.event==7: sprite(TOW,finish-151,593,337,152)
		elif m.event==5: sprite(DROP,finish-54,622,112,132)
		elif m.event==4: glow(Vector2(finish,678),26,VIOLET)
		elif m.event==9: box(finish-30,520,62,281,STEEL,GOLD)
	if cue and not c.jumps:
		box(284,814,267,13,col)
		text(295,509,"점프",38,MINT,250,true,CENTER)
	if c.mission=="ledge" and c.jumps==1 and 5.46-c.time<.66 and 5.46-c.time>.24 and not c.easy:
		fit(244,291,"한 번 더!",40,342,GOLD,true,CENTER)
	middle(912,c.MISSIONS[c.mission][1],29,ICE)

func action_view():
	if not m.event: super(); return
	var c=course
	field(false,true)
	if c.mode=="RUN": running_scene(c)
	else: flight_scene(c)
	box(0,107,1920,88,Color("07192df9"))
	fit(67,126,c.mode+"     /     "+c.MISSIONS[c.mission][0],31,1100,ICE,true)
	var state=("통과  %d / %d"%[c.passed,c.gates.size()] if c.gates else "목표까지  %d m"%maxi(0,ceili((c.duration-c.time)*22)))
	fit(1184,128,("느리게    " if c.easy else "")+state,28,636,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	box(0,193,1920*c.time/c.duration,5,GOLD)
	if warmup>0:
		label_on_glass(351,c.MISSIONS[c.mission][1],37)
		label_on_glass(465,"Space 또는 클릭으로 점프   ·   공중에서 한 번 더 가능" if c.mode=="RUN" else "Space 또는 클릭으로 상승   ·   놓으면 하강",27,MINT)
