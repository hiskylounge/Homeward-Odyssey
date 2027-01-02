extends "res://campaign/instruments.gd"
const V=preload("res://campaign/voyage6/voyage.gd")
const Helm=preload("res://campaign/voyage6/helm.gd")
const HUES=[Color("cba698"),Color("b895ea"),Color("54cbbc"),Color("5d98ed"),Color("8ba8d1"),Color("f49b5e"),Color("6ccdcc")]
const LILAC=Color("c5b2ff")
const KEYS=["E","Q","X"]
var helm
var sky
var regions={}
var pick=-1
var layer="home"
var course
var notice=""
var busy=0.0
var tip=""
var tip_time=0.0
var index=0
var page=[]

func equipment():
	prepare_fonts()
	sky=ColorRect.new()
	sky.size=Vector2(1920,1080)
	sky.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sky.material=ShaderMaterial.new()
	sky.material.shader=preload("res://campaign/voyage6/sky.gdshader")
	sky.z_index=-1
	sky.hide()
	add_child(sky)
	if DisplayServer.get_name()!="headless": build_sounds()

func sky_frame():
	sky.visible=layer=="play" and helm!=null
	if not sky.visible: return
	var off=helm.offset()
	var mat=sky.material
	var idx=m.s.leg
	mat.set_shader_parameter("center",helm.end+off)
	mat.set_shader_parameter("origin",Vector2(-280,120)+off)
	mat.set_shader_parameter("drift",helm.p)
	mat.set_shader_parameter("tint",HUES[idx])
	mat.set_shader_parameter("old_tint",HUES[idx-1])
	mat.set_shader_parameter("size",202 if idx!=4 else 141)
	mat.set_shader_parameter("key",float(idx))
	mat.set_shader_parameter("clock_time",age)
	mat.set_shader_parameter("noise_level",helm.turbulence())

func control(k,r,label,hot="",font=30):
	regions[k]=r
	var a=pick==k
	box(r.position.x,r.position.y,r.size.x,r.size.y,Color("103841fa") if a else Color("0c2136f7"),MINT if a else Color("52738b"))
	if a: box(r.position.x,r.position.y,5,r.size.y,MINT)
	var pad=24
	if hot!="":
		pad=76
		text(r.position.x+19,r.get_center().y-16,hot,23,MINT if a else DIM,50,true,HORIZONTAL_ALIGNMENT_CENTER)
	fit(r.position.x+pad,r.get_center().y-font*0.64,label,font,r.size.x-pad-28,MINT if a else ICE,true)

func vertical(items,left=89,w=948):
	var y=949-items.size()*94
	for i in items.size(): control(i,Rect2(left,y+94*i,w,80),items[i],str(i+1))
	return y

func rail():
	box(0,0,1920,95,Color("050f1dee"))
	box(65,44,44,4,MINT)
	var t="아르고-4     /     첫 여섯 항해"
	if layer not in ["home","new"]:
		t="프롤로그    /    불시착" if not m.s.leg else ("항해  %02d    /    "%m.s.leg)+V.PLACES[m.s.leg]
		if m.phase in ["lab","silence","finish"]: t="아크-벨    /    침묵 구역"
		for i in 6:
			box(818+i*61,42,49,7,MINT if i<m.s.visits else (GOLD if i==m.s.leg-1 else Color("28405b")))
		text(1205,27,"%02d / 06"%m.s.visits,26,DIM,161,true)
	fit(136,24,t,30,655,MINT,true)
	var badge="HOMEWARD    /    v0.16"
	if m and m.s.gear>=0 and not layer in ["home","new"]: badge=V.GEAR[m.s.gear]+"    ·    연결"
	text(1430,28,badge,24,GOLD,418,true,HORIZONTAL_ALIGNMENT_RIGHT)

func foot():
	box(0,997,1920,83,Color("05111ef7"))
	var a="↑ ↓   선택     Enter   결정     숫자 또는 클릭     J   일지     Esc   메뉴"
	if layer in ["home","new"]: a="방향키와 Enter 또는 마우스로 선택"
	elif layer=="journal": a="← →   기록 이동      J   닫기"
	elif layer=="play" and helm and m.phase in V.ORBIT:
		a="표시된 키 또는 클릭으로 행동      오른쪽 키를 다시 눌러 통과      J   일지      Esc   정지"
	elif layer=="play" and m.phase=="knock":
		a="Space 또는 클릭으로 두 번 두드리기      J   일지      Esc   정지"
	elif layer=="play" and helm:
		a="방향키 / WASD / 마우스 누른 채 조종      Shift  가속      J  일지      Esc  정지"
	elif layer=="play" and course: a="Space 또는 클릭으로 점프     공중에서 한 번 더 가능      Esc   정지"
	elif layer=="play" and pick==-1: a="숫자 또는 클릭으로 결정      방향키로 고른 뒤 Enter      J   일지      Esc   메뉴"
	fit(65,1017,notice if notice else a,24,1500,RED if notice else DIM)
	text(1560,1017,("M   소리 꺼짐" if quiet else "M   소리 켜짐"),23,DIM,290,false,HORIZONTAL_ALIGNMENT_RIGHT)

func panel():
	if layer=="journal":
		book_page()
		return
	if layer=="home":
		halo(1450,510,312,MINT)
		for p in 3:
			var center=Vector2(1450,510)+Vector2.from_angle(age*0.04+0.8+TAU*p/3.0)*305
			glow(center,6,HUES[2*p+1])
		ship(1395,515+sin(age*1.4)*10,625,-0.22)
		text(86,170,"HOMEWARD",93,ICE,-1,true)
		text(86,268,"ODYSSEY",93,MINT,-1,true)
		text(92,415,"회중시계 속 그 집으로.",37,ICE)
		if m: text(91,508,"지난 항해     %d / 6    ·    "%m.s.visits+("침묵 구역" if m.phase in ["lab","silence","finish"] else V.PLACES[m.s.leg]),26,GOLD)
		vertical(page[2],92,831)
		return
	if layer=="play" and m.phase=="finish":
		review()
		return
	fit(87,164,page[0],54,920,ICE,true)
	var y=para(92,278,page[1],32,900,ICE)
	var art=page[3]
	if art in plates: illustration(art,"")
	elif art=="clock":
		halo(1450,531,313,GOLD)
		watch(Vector2(1450,540))
	elif art=="gear":
		var i=maxi(0,pick)
		var col=[MINT,GOLD,LILAC][i]
		halo(1452,505,280,col)
		ring(1452,505,199,col,4)
		if i==1:
			var dir=Vector2.from_angle(-0.63+sin(age)*0.13)
			var o=Vector2(1452,505)
			draw_colored_polygon(PackedVector2Array([o+dir*176,o+dir.orthogonal()*31,o-dir*120,o-dir.orthogonal()*31]),col)
		else:
			for k in 29:
				var h=11+absf(sin(k*0.8+age*3.0))*(93 if i==0 else 16)
				box(1294+k*11,505-h,5,h*2,col)
		text(1130,833,V.GEAR[i],32,col,644,true,HORIZONTAL_ALIGNMENT_CENTER)
	elif art=="wave":
		halo(1450,510,302,LILAC)
		for sign_y in [-1,1]:
			var pts=PackedVector2Array()
			for j in 236: pts.append(Vector2(1096+j*3,514+sin(j*0.1-age*2.35)*sign_y*87*sin(PI*j/235.0)))
			draw_polyline(pts,MINT if sign_y==1 else LILAC,5,true)
	else: ship(1430,515,454,-0.18)
	if layer=="play" and m.phase=="knock":
		for k in 2: ring(1220+430*k,798,21,GOLD if m.s.knocks>k else DIM,8)
		if m.s.knocks==1: text(92,593,"한 번 더.",29,GOLD)
	var first=vertical(page[2])
	if y>first-10 and page[0] not in overflow: overflow.append(page[0])

func book_page():
	var logs=m.s.book
	var entry=logs[index]
	text(100,158,"항해 일지",57,ICE,-1,true)
	text(102,260,"기록    %02d / %02d"%[index+1,logs.size()],28,MINT)
	box(94,343,1730,388,Color("081a2ee8"),Color("35556e"))
	fit(150,401,entry.title,42,1520,ICE,true)
	para(150,508,entry.body,33,1538,DIM)
	for n in 3: control(n,Rect2(94+585*n,841,554,83),["이전 기록","다음 기록","일지 닫기"][n],str(n+1))

func review():
	text(94,142,page[0],53,ICE,-1,true)
	para(95,222,page[1],28,1650,DIM)
	for i in m.s.history.size():
		var r=m.s.history[i]
		var y=345+i*62
		text(99,y,"%02d    %s"%[i+1,V.PLACES[i+1]],25,MINT,254,true)
		var events=m.s.book.filter(func(x): return x.title==V.PLACES[r.leg])
		if events: fit(388,y,events.back().body,26,1400,ICE)
	var row=[]
	for i in 5: row.append(V.TRAITS[i]+"  "+str(m.s.v[i]))
	fit(99,759,"     ".join(row)+"           오르와 나눈 신호  "+str(m.s.bond)+"           "+V.GEAR[m.s.gear],26,1700,GOLD)
	for n in 2: control(n,Rect2(98+862*n,864,830,84),page[2][n],str(n+1))

func asteroid(pt,r,idx):
	var points=PackedVector2Array()
	var light=PackedVector2Array()
	for j in 13:
		var p=pt+Vector2.from_angle(j*TAU/12.0+idx)*r*(1.0+0.13*sin(j%12*7.2+idx))
		points.append(p)
		if j<6: light.append(p)
	draw_colored_polygon(points,Color("253348"))
	draw_polyline(points,Color("66788b"),3,true)
	for j in [1,4,6,9]:
		draw_colored_polygon(PackedVector2Array([pt,points[j],points[j+1]]),Color("364b60"))
	draw_polyline(light,Color("b88a63"),4,true)
	for j in 3:
		draw_circle(pt+Vector2.from_angle(j*2.1+idx)*r*0.48,r*(0.16-0.025*j),Color("192739"))

func beacon(pt,col,caption,r=89):
	ring(pt.x,pt.y,r,col,4)
	ring(pt.x,pt.y,r+10+sin(age*2.4)*6,Color(col,.36),2)
	for j in 4:
		var dir=Vector2.from_angle(TAU*j/4)
		draw_line(pt+dir*(r-16),pt+dir*(r+19),col,3)
	if caption and pt.x<1970 and pt.x>0:
		var label_y=pt.y-r-77 if pt.y-r-77>=194 else pt.y+r+27
		if label_y>=194 and label_y<=829:
			box(pt.x-150,label_y,300,50,Color("051427e0"))
			fit(pt.x-140,label_y+6,caption,25,280,col,true,HORIZONTAL_ALIGNMENT_CENTER)

func station(pt):
	var base=pt+Vector2(0,17*sin(age*0.45))
	draw_set_transform(base,-0.17,Vector2.ONE)
	box(-205,-10,410,22,Color("465365"),DIM)
	for a in [-1,1]:
		box(113*a-66,-61,132,122,Color("1b3852"),DIM)
		for j in 5: box(113*a-53+j*24,-58,2,116,Color("4284a3"))
		box(113*a-66,-3,132,5,DIM)
	box(-36,-91,72,188,INK,DIM)
	box(-18,-128,35,51,DIM)
	for k in 4: box(-23,-55+k*35,46,13,GOLD)
	ring(0,0,87,Color("94bace"),10)
	ring(0,0,69,Color("47799f"),4)
	glow(Vector2(0,-132),6,RED)
	draw_set_transform(Vector2.ZERO)

func runway():
	var c=course
	field(false,true)
	ground(c)
	if m.phase=="sand":
		for n in 66:
			var o=Vector2(fposmod(n*395-c.time*633,1920),225+(n*117)%600)
			draw_line(o,o+Vector2(77,-21),Color(GOLD,0.35),2)
	var x=c.X+(c.duration-c.time)*c.SPEED
	if x<2160:
		if m.phase=="sand": sprite(TOW,x-180,605,359,169)
		elif m.phase=="canyon": ring(x,684,74,LILAC,13)
		else: box(x-54,561,126,235,Color("213c50"),GOLD)
	box(0,94,1920,100,Color("061328e5"))
	text(67,113,{"wreck":"잔해 너머로   /   오르를 찾아라","canyon":"협곡 바닥으로   /   드릴까지 이동","sand":"폭풍 속으로   /   선교 아래 고리까지 이동"}[m.phase],33,MINT,-1,true)
	text(978,120,"발밑이 켜질 때 점프   ·   Space 또는 클릭",28,ICE)
	box(0,189,1920*c.time/c.duration,5,GOLD)
	if c.jump_in()>0.26 and c.jump_in()<0.6 and c.jumps==0:
		box(292,815,250,13,MINT)
		text(292,512,"점프",39,MINT,258,true,HORIZONTAL_ALIGNMENT_CENTER)
