extends "res://campaign/instruments.gd"
const V=preload("res://campaign/voyage17/voyage.gd")
const Course=preload("res://campaign/route8/course.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const BLUE=Color("7fcfee")
var edition="v0.17"
var window
var layer="home"
var page=[]
var regions={}
var busy=0.0
var notice=""
var pick=-1
var index=0
var course
var transition=0.0
var warmup=0.0
var cue=false

func equipment():
	prepare_fonts()
	window=Sprite2D.new()
	window.texture=CABIN
	window.centered=false
	window.scale=Vector2(1920,1080)/CABIN.get_size()
	window.material=ShaderMaterial.new()
	window.material.shader=preload("res://campaign/voyage17/window.gdshader")
	window.z_index=-1
	add_child(window)
	if DisplayServer.get_name()!="headless": build_sounds()

func hue(place):
	return Color(V.CHART[place][2]) if place else Color("9fcae1")

func window_frame():
	window.visible=not (layer=="play" and course)
	if not window.visible: return
	var mat=window.material
	var moving=layer=="play" and m and m.phase=="warp"
	var here=m and layer not in ["home","new"]
	mat.set_shader_parameter("destination",hue(m.event if here else 0))
	mat.set_shader_parameter("departure",hue(m.s.previous if here else 0))
	mat.set_shader_parameter("travel",transition/V.WARP_SECONDS if moving else -1.)
	mat.set_shader_parameter("shade",0.06 if layer=="play" else .25)

func panel(x,y,w,h,bg=Color("061f32f5"),edge=Color("427389"),radius=20):
	var style=StyleBoxFlat.new()
	style.bg_color=bg
	style.border_color=edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_size=9
	style.shadow_color=Color("00051050")
	draw_style_box(style,Rect2(x,y,w,h))

func middle(y,line,sz,col=ICE,w=1110,strong=true):
	fit(960-w*.5,y,line,sz,w,col,strong,CENTER)

func label_on_glass(y,line,sz=48,col=ICE):
	var w=bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x+100
	w=minf(1230,w)
	panel(960-w/2,y-12,w,sz+43,Color("031122b5"),Color("00000000"),24)
	middle(y,line,sz,col,w-38)

func button(i,x,y,w,h,label,desc="",col=MINT):
	var on=i==pick
	var rect=Rect2(x,y,w,h)
	regions[i]=rect
	panel(x,y,w,h,Color("124458f9") if on else Color("092639f5"),col if on else Color("365e72"),14)
	var cy=y+h/2
	draw_circle(Vector2(x+49,cy),24,Color(col,.17))
	ring(x+49,cy,24,Color(col,.66),1.7)
	text(x+20,cy-18,str(i+1),27,col,58,true,CENTER)
	fit(x+96,cy-(43 if desc else 23),label,34,w-170,col if on else ICE,true)
	if desc: fit(x+96,cy+3,desc,26,w-165,Color("c0dbe4"))
	draw_polyline(PackedVector2Array([Vector2(x+w-51,cy-10),Vector2(x+w-40,cy),Vector2(x+w-51,cy+10)]),col if on else DIM,3,true)

func header():
	var active=m and layer not in ["home","new"]
	var title="아르고-4     /     "+edition
	if active:
		title="프롤로그     /     아르고-4"
		if m.s.leg:
			var loc="조종실" if m.phase=="route" else V.CHART[m.event][0]
			if m.phase in ["chair","port","lab","finish"]: loc={"chair":"옛 도시 부두","port":"아크-벨","lab":"원형체 연구소","finish":"항해 기록"}[m.phase]
			if m.phase=="warp": loc="워프"
			if m.s.get("ring_active",false): loc=m.s.get("hazard_name","별고리")
			title="항해  %02d   /   "%m.s.leg+loc
	panel(39,28,474,65,Color("051426ed"),Color("33566b"),15)
	box(66,59,30,4,MINT)
	fit(118,40,title,28,372,ICE,true)
	if active:
		panel(1396,28,484,65,Color("051426ed"),Color("33566b"),15)
		for j in 6:
			box(1422+39*j,56,28,8,MINT if j<m.s.visits else (GOLD if j==m.s.leg-1 else Color("37556d")))
		fit(1662,41,V.GEAR[m.s.gear] if m.s.gear>=0 else "전원 대기",26,181,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
		if m.s.gear>=0 and layer=="play" and m.at_window:
			var bulb=[Vector2(1375,942),Vector2(685,902),Vector2(1010,1003)][m.s.gear]
			glow(bulb,6+sin(age*2)*1.2,GOLD)

func footer():
	var tip="↑ ↓   선택      Enter   결정      숫자 또는 클릭"
	if layer=="journal": tip="← →   기록 이동      J   일지 닫기"
	elif layer=="play":
		if m.at_window: tip="J   항해 일지      Esc   정지"
		elif course: tip="Space 또는 클릭   "+("점프  ·  공중에서 한 번 더 가능" if course.mode=="RUN" else "짧게 누르면 상승  ·  놓으면 하강")+"      Esc   정지"
		elif m.phase=="knock": tip="Space 또는 클릭   격벽 두드리기"
		else: tip+="      J   일지      Esc   정지"
	box(0,1010,1920,70,Color("03111fed"))
	fit(63,1026,notice if notice else tip,24,1500,RED if notice else DIM)
	text(1560,1026,"M   소리 꺼짐" if quiet else "M   소리 켜짐",24,DIM,295,false,HORIZONTAL_ALIGNMENT_RIGHT)

func home_page():
	box(0,255,1920,360,Color("020f2069"))
	middle(306,"HOMEWARD  ODYSSEY",83,ICE,1540)
	middle(438,"회중시계 속 그 집으로",36,MINT)
	middle(535,"첫 여섯 항해     /     조종실",25,ICE)
	if m: middle(606,"지난 항해    %d / 6    ·    "%m.s.visits+("불시착 지점" if not m.event else V.CHART[m.event][0]),25,GOLD)
	for i in page[2].size():
		button(i,520,969-(page[2].size()-i)*96,880,84,page[2][i])

func destination():
	label_on_glass(363,page[0],54)
	var y=983
	if m.s.assisted and m.s.leg==5:
		draw_dashed_line(Vector2(642,490),Vector2(1316,450),MINT,4,12)
		for j in 3: glow(Vector2(642,490).lerp(Vector2(1316,450),fposmod(age*.24+j*.33,1.)),6,MINT)
	# Keep the final response in the cockpit while choosing the next planet.
	panel(365,549,1190,420,Color("052136f2"))
	fit(408,575,m.s.news,29,1102,ICE)
	fit(408,629,"행성 선택     ·     한 곳을 고르면 바로 출발한다",23,1090,MINT,true)
	for i in 2:
		var p=m.offers[i]
		var info=V.CHART[p]
		var name=info[0]
		if m.s.gear==1: name+="     ·     "+str((p*7+1)%12+1)+"시 방향"
		button(i,391,690+i*130,1138,116,name,info[1],hue(p))

func dialogue():
	var rows=page[2].size()
	var head=964-rows*91
	var top=head-218
	if layer=="play" and m.s.news and m.phase in ["chair","port","lab"]:
		panel(365,top-95,1190,77,Color("072535f5"),Color("376276"))
		fit(400,top-77,m.s.news,28,1120,MINT)
	elif layer=="play" and m.phase=="knock":
		for i in 2: ring(910+i*100,407,19,GOLD if i<m.s.knocks else DIM,6)
	elif layer=="play" and m.phase=="intro":
		label_on_glass(370,"멎은 시계")
	elif layer=="play" and m.phase=="signal":
		if m.event==7:
			sprite(TOW,1099,340+cos(age*2)*6,376,171)
			glow(Vector2(1183,414+cos(age*2)*6),7+4*sin(age*6),GOLD)
		elif m.event in [14,2,31]: sprite(DRONE,1116,332+cos(age*2)*9,265,141)
		if m.event in [2,14,9]:
			if m.aids: label_on_glass(275,"저항기   ·   잡음 억제",26,MINT)
			elif timer<1.7:
				for j in 7:
					box(473,335+fposmod(j*76+age*111,144),911,3,Color("becff137"))
		elif m.s.gear==0 and m.event in [7,17,20,15,21]: label_on_glass(275,"번역기   ·   음성 수신",25,MINT)
	panel(365,top,1190,982-top,Color("052136f5"))
	fit(407,top+23,page[0],29,1090,MINT,true)
	var y=para(407,top+76,page[1],31,1106,ICE)
	if y>head+3 and page[0] not in overflow: overflow.append(page[0])
	for i in rows:
		button(i,390,head+91*i,1140,80,page[2][i])

func travel():
	if m.phase=="warp":
		panel(687,727,546,93,Color("041422dd"),Color("284863"),14)
		middle(744,V.CHART[m.event][0]+"  방면",32,ICE)
		var t=transition/V.WARP_SECONDS
		box(730,803,460,4,Color("43617b"))
		box(730,803,460*clampf(t,0,1),4,MINT)
	else:
		label_on_glass(389,V.CHART[m.event][0]+"에 도착했다",46)
		middle(742,"신호 수신 중"+".".repeat(1+int(transition*3)%3),29,MINT)

func journal():
	var note=m.s.book[index]
	panel(266,225,1388,704)
	fit(334,272,"항해 일지    /    %02d  ·  %02d"%[index+1,m.s.book.size()],30,1200,MINT,true)
	fit(334,389,note.title,51,1176,ICE,true)
	para(334,499,note.body,33,1210,DIM)
	for i in 3: button(i,326+i*428,775,407,90,["이전 기록","다음 기록","일지 닫기"][i])

func review():
	panel(223,158,1474,807)
	fit(271,195,page[0],45,1270,ICE,true)
	fit(271,267,m.s.book.back().body,29,1320,MINT)
	for j in 6:
		var r=m.s.history[j]
		var y=355+67*j
		fit(275,y,"%02d   "%(j+1)+V.CHART[r.place][0],27,300,hue(r.place),true)
		fit(593,y,r.body,26,1035,ICE)
	var traits=[]
	for j in 5: traits.append(V.TRAITS[j]+"  "+str(m.s.v[j]))
	fit(272,778,"      ".join(traits)+"        오르와 나눈 신호  "+str(m.s.bond),26,1340,GOLD)
	for i in 2: button(i,270+i*707,848,671,85,page[2][i])

func action_view():
	var c=course
	field(false,true)
	if c.mode=="RUN":
		ground(c)
		var finish=c.X+(c.duration-c.time)*c.SPEED
		if finish<2080:
			if m.event==7: sprite(TOW,finish-183,610,369,175)
			elif m.event==5: sprite(DROP,finish-71,641,141,161)
			elif m.event==4: ring(finish,667,79,Color("bd99f2"),10)
			else: box(finish-43,557,86,252,Color("274857"),GOLD)
		if cue and not c.jumps:
			box(285,815,262,14,MINT)
			text(292,512,"점프",40,MINT,258,true,CENTER)
	else:
		flight(c,m)
		if m.event==14: sprite(DRONE,38,c.y-66,229,124)
		if m.event==2:
			for j in 26:
				var a=Vector2(fposmod(j*389-c.time*398,1950),200+(j*193)%612)
				draw_line(a,a+Vector2(-35,85),Color("9ed3f388"),3,true)
	box(0,115,1920,84,Color("061528f5"))
	fit(68,130,c.mode+"     /     "+m.s.task,32,1270,ICE,true)
	fit(1353,134,"느리게 진행" if m.s.slow else ("발밑이 빛날 때 점프" if c.mode=="RUN" else "기체 중심을 원 안에 맞추기"),26,498,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	box(0,195,1920*c.time/c.duration,5,GOLD)
	if m.s.assisted and m.s.leg==5 and warmup<=0:
		panel(624,228,672,65,Color("092734ec"))
		middle(239,"수송선 지도   ·   첫 장애물 우회" if c.mode=="RUN" else "수송선 지도   ·   진입 구간 확장",26,MINT)
	if warmup>0: label_on_glass(389,"발밑이 빛날 때 점프" if c.mode=="RUN" else "짧게 누르면 상승  ·  놓으면 하강",37)

func _draw():
	regions.clear()
	match layer:
		"home": home_page()
		"journal": journal()
		"new","pause": dialogue()
		"play":
			match m.phase:
				"action": action_view()
				"warp","arrival": travel()
				"route": destination()
				"finish": review()
				_: dialogue()
	header()
	footer()
