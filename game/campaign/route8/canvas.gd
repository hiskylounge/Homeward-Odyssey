extends Node2D
## Canvas and moving scenery. The simulation owns every collision coordinate.
const CABIN = preload("res://assets/campaign/cockpit.jpg")
const ORBIT = preload("res://assets/campaign/orbit.png")
const SCOUT = preload("res://assets/campaign/scout.png")
const DRONE = preload("res://assets/route8/drone.png")
const TOW = preload("res://assets/route8/tow.png")
const DROP = preload("res://assets/route8/water.png")
const RUNNER = [
	preload("res://assets/run/stride_1.png"),preload("res://assets/run/stride_2.png"),
	preload("res://assets/run/stride_3.png"),preload("res://assets/run/stride_4.png")]
const ICE = Color("eff8ff")
const DIM = Color("b4cfe4")
const MINT = Color("82f5df")
const GOLD = Color("ffd08e")
const RED = Color("ff947e")
const INK = Color("071426")
const BOX = Color("102439ed")
var face = SystemFont.new()
var bold = SystemFont.new()
var age = 0.0
var plates = {}
var timer = 0.0

func prepare_fonts():
	face.font_names = ["Malgun Gothic","Noto Sans CJK KR","Arial"]
	bold.font_names = face.font_names
	bold.font_weight = 700
	for key in ["05","07","09","16","17","21","26","31","video"]:
		plates[key] = load("res://assets/route8/signal_%s.png" % key)

func text(x,y,value,px=30,col=ICE,width=-1,heavy=false,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(bold if heavy else face,Vector2(x,y+px),str(value),align,width,px,col)

func para(x,y,value,px,width,col=ICE):
	# Preserve explicit paragraph breaks and keep Korean words together.
	var row = ""
	for line in str(value).split("\n"):
		for word in line.split(" ",false):
			var tmp = word if row == "" else row+" "+word
			if row != "" and face.get_string_size(tmp,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
				text(x,y,row,px,col)
				y += px*1.53
				row = word
			else: row = tmp
		text(x,y,row,px,col)
		row = ""
		y += px*1.53
	return y

func box(x,y,w,h,col,edge=Color.TRANSPARENT):
	var r = Rect2(x,y,w,h)
	draw_rect(r,col)
	if edge.a > 0.0: draw_rect(r,edge,false,2.0)

func sprite(tex,x,y,w,h,alpha=1.0):
	draw_texture_rect(tex,Rect2(x,y,w,h),false,Color(1,1,1,alpha))

func ring(x,y,r,col,thickness=2.0):
	draw_arc(Vector2(x,y),r,0,TAU,84,col,thickness,true)

func glow(pt,r,col):
	for i in range(5,0,-1):
		draw_circle(pt,r*i,Color(col,0.09))
	draw_circle(pt,r,col)

func ship(x,y,w,tilt=0.0):
	draw_set_transform(Vector2(x,y),tilt)
	glow(Vector2(-w*0.32,0),w*0.046,Color("61cffb"))
	sprite(SCOUT,-w*0.5,-w/3.0,w,w/1.5)
	draw_set_transform(Vector2.ZERO)

func field(in_cabin=false,action=false):
	sprite(CABIN if in_cabin else ORBIT,0,0,1920,1080)
	box(0,0,1920,1080,Color("04102545") if action else (Color("040e20ac") if in_cabin else Color("061225db")))
	if not action:
		for i in 35:
			draw_line(Vector2(i*30,0),Vector2(i*30,1080),Color(INK,0.69-i*0.009),31.0)
	for i in 52:
		draw_circle(Vector2(fposmod(2020+i*311-age*(6+i%12),1920),119+(i*271)%846),0.85+i%2,Color(ICE,0.2+0.16*sin(age+i)))

func grid(x,y,w,h):
	for i in range(0,w,56): box(x+i,y,1,h,Color("87b1d218"))
	for i in range(0,h,56): box(x,y+i,w,1,Color("87b1d218"))

func illustration(key,caption):
	var art = plates[key]
	sprite(art,1038,195+sin(age*1.7)*6,802,633)
	text(1048,825,caption,27,MINT,785,true,HORIZONTAL_ALIGNMENT_CENTER)

func floor_shape(c):
	var pts = PackedVector2Array([Vector2(-80,1010)])
	for i in 23:
		var n = i + int(c.time)
		pts.append(Vector2(i*101-fposmod(c.time,1.0)*101,848+sin(n*4.6)*31+cos(n*6.1)*18))
	pts.append(Vector2(2080,1000))
	draw_colored_polygon(pts,Color("0b2943"))
	draw_polyline(pts,Color("64859c"),3.0,true)

func ground(c):
	var sea = c.phase == "sea"
	var hue = MINT if sea else GOLD
	# Side-scrolling reefs on the shore and a separate ridge line in the fields.
	if not sea:
		box(0,168,1920,654,Color("48193744"))
		for layer_index in 2:
			var ridge = PackedVector2Array([Vector2(-100,996)])
			var offset = c.time*(52.0+layer_index*69.0)
			for i in 44:
				var n = i+int(offset/56.0)
				ridge.append(Vector2(56*i-fposmod(offset,56.0),611+layer_index*119+sin(n*0.33)*51+cos(n*0.41)*64))
			ridge.append(Vector2(2492,996))
			draw_colored_polygon(ridge,Color("362742") if layer_index==0 else Color("693d48"))
			draw_polyline(ridge,Color("eead79aa"),2,true)
		for j in 28:
			var x = fposmod(j*151.0-c.time*230.0,2040.0)-50
			var h = 33.0+sin(j*5.0)*19.0
			var leaf = PackedVector2Array([Vector2(x-10,814),Vector2(x+sin(age+j*7)*10,814-h),Vector2(x+9,814)])
			draw_colored_polygon(leaf,Color("68dcd7"))
	else:
		box(0,706,1920,110,Color("095175c8"))
	for j in 5:
		var line = PackedVector2Array()
		for i in 161:
			line.append(Vector2(i*12.0,743.0+j*32+sin(i*0.092+c.time*2+j)*18))
		draw_polyline(line,Color(hue,0.33),3,true)
	box(0,c.FLOOR_Y,1920,188,Color("173448"))
	box(0,c.FLOOR_Y,1920,9,hue)
	for i in 23:
		var off = fposmod(2000.0+i*94-c.time*c.SPEED,2068)
		draw_line(Vector2(off,835),Vector2(off-52,923),Color("325066"),8,true)
	for r in c.rocks:
		var x = c.rock_x(r)
		var y = c.FLOOR_Y
		var h = r[1]
		var w = r[2]*0.58
		var rock = PackedVector2Array([Vector2(x-w,y),Vector2(x-w*0.76,y-h*0.78),Vector2(x-w*0.19,y-h),Vector2(x+w*0.63,y-h*0.95),Vector2(x+w,y),Vector2(x-w,y)])
		draw_colored_polygon(rock,Color("29506b"))
		draw_polyline(rock,hue,4,true)
		draw_line(rock[2],Vector2(x+11,y),Color("6496aa"),4,true)
		if c.phase not in ["bench","handle","wire","sea"] and x > c.X and x-c.X < 240.0 and c.jumps == 0:
			text(c.X-73,c.y-274,"점프",32,GOLD,146,true,HORIZONTAL_ALIGNMENT_CENTER)
	var goal = c.X + (c.duration-c.time)*c.SPEED
	if goal < 2020:
		box(goal,503,4,308,hue)
		glow(Vector2(goal,504),9,hue)
		if sea: sprite(DROP,goal-78,592,157,190)
		elif c.phase=="bench" and c.device=="stabilizer":
			for j in 3: draw_line(Vector2(goal-95+j*80,604),Vector2(goal-95+j*80,814),GOLD,13)
			draw_line(Vector2(goal-129,648),Vector2(goal+107,648),GOLD,13)
			ring(goal+46*sin(c.time*6),704,39,MINT,8)
		elif c.phase=="bench" and c.device=="compass":
			for i in 4: ring(goal,725,20+fposmod(c.time*68+i*24,96),Color(MINT,0.78),3)
			glow(Vector2(goal,725),14,GOLD)
		elif c.phase=="bench" and c.device=="booster":
			for j in 2:
				var x = goal-79+j*97
				draw_line(Vector2(x+48,616),Vector2(x,806),GOLD,56)
				draw_line(Vector2(x+48,616),Vector2(x,806),INK,39)
		elif c.phase in ["bench","handle"]: sprite(plates["17"],goal-162,535,324,255)
		elif c.phase=="wire":
			draw_line(Vector2(goal-138,736),Vector2(goal,647),GOLD,6)
			glow(Vector2(goal,647),15,MINT)
		else:
			var marker = {"mine":"암벽","flee":"수로","sand":"바위"}[c.phase]
			box(goal-64,619,128,63,INK,GOLD)
			text(goal-64,632,marker,25,GOLD,128,true,HORIZONTAL_ALIGNMENT_CENTER)
	var pose = int(c.time*10.0)%4 if c.jumps == 0 else 1
	if c.phase=="bench" and c.device=="booster" and c.time<1.5:
		var h = 519-420*smoothstep(0.62,1.5,c.time)
		ship(c.X,h,292,-0.07)
		for j in [-1,1]: glow(Vector2(c.X+j*46,h+62),17,GOLD)
	if c.phase!="bench" or c.device!="booster" or c.time>0.62:
		sprite(RUNNER[pose],c.X-103,c.y-206,206,206)
	if sea: sprite(DROP,c.X+15,c.y-141,57,68)

func flight(c,model):
	var x = c.gate_x()
	var col = GOLD if c.phase == "ring" else MINT
	var h = c.target
	for edge in [c.MIN_Y-38,c.MAX_Y+38]:
		draw_dashed_line(Vector2(0,edge),Vector2(1920,edge),Color(RED,0.62),3,22)
	if c.phase in ["first","second","solo"]:
		for sign_y in [-1,1]:
			var y = h + 228*sign_y
			box(x-45,0 if sign_y<0 else y,90,y if sign_y<0 else 968-y,Color("172f42"),Color("6b889f"))
			for j in 8: box(x-39+j*9,0 if sign_y<0 else y,8,y if sign_y<0 else 968-y,Color("33566d").lightened(j*0.054))
			box(x-53,y-10,106,20,GOLD)
	elif c.phase == "hook":
		sprite(TOW,x-229,h+68,458,213)
		draw_line(Vector2(x,h+48),Vector2(x,h+153),GOLD,8)
		for i in 55:
			var px = fposmod(4000+i*139-c.time*(760+i),1950)
			draw_line(Vector2(px,440+i*7),Vector2(px+59,430+i*7),Color(GOLD,0.44 if c.time<2.1 else 0.14),4,true)
	draw_dashed_line(Vector2(c.X,c.y),Vector2(x,h),Color(col,0.6),3,15)
	draw_circle(Vector2(x,h),c.radius,Color(col,0.11))
	ring(x,h,c.radius,col,5)
	ring(x,h,c.radius-9,Color(col,0.6))
	var tag = {"first":"1","second":"2","hook":"견인","ring":"복귀"}.get(c.phase,"통과")
	text(x-105,h-30,tag,40,col,210,true,HORIZONTAL_ALIGNMENT_CENTER)
	if c.phase in ["first","second","ring"]:
		var rear = Vector2(137,clampf(c.y-c.vy*0.24,226,848))
		var taut = c.tension and c.phase=="second" and c.time<1.15
		draw_line(rear,Vector2(c.X-40,c.y),GOLD if taut else ICE,9 if taut else 4,true)
		if taut: glow(rear.lerp(Vector2(c.X-40,c.y),fposmod(c.time*2,1)),12,GOLD)
		if c.phase=="first" and c.duration-c.time<0.78 and c.warn_early:
			text(670,215,"곧 분사   ·   잠시 놓기" if c.burst else ("다음 표지   ·   높이 유지" if c.high else "곧 상승   ·   다음 표지 ↑"),31,GOLD,580,true,HORIZONTAL_ALIGNMENT_CENTER)
		sprite(TOW,rear.x-108,rear.y-42,216,99)
		if c.phase == "second" and c.time < 2.45:
			var voice = "voice" in model.s.flags
			box(710,198,500,81,Color("081426eb"))
			var note = "후미   “지금, 위로!”" if voice else "표지 02    ↑   상승"
			if c.high: note = "표지 02    →   높이 유지"
			if c.tension: note = "줄이 당겼다    ↑   상승"
			if c.burst:
				note = "분사 완료   ·   높이 조절"
				if c.time<0.5: glow(Vector2(c.X,c.y+86),29,GOLD)
			text(710,213,note,34,GOLD,500,true,HORIZONTAL_ALIGNMENT_CENTER)
	if c.phase == "hook" and c.time < 2.1:
		text(705,240,"돌풍 통과 중",33,GOLD,510,true,HORIZONTAL_ALIGNMENT_CENTER)
	if c.ready and not c.result and c.vy > 80 and c.y>710:
		box(130,777,192,62,Color("321923e0"))
		text(137,787,"↑  상승",27,GOLD,176,true,HORIZONTAL_ALIGNMENT_CENTER)
	elif c.ready and not c.result and c.y<318:
		text(119,353,"↓  놓기",27,GOLD,178,true,HORIZONTAL_ALIGNMENT_CENTER)
	ship(c.X,c.y,216,clampf(c.vy/1300.0,-0.27,0.24))

func combat(c):
	var h = c.gun_y()
	if c.phase == "shot" or c.next_shot-c.time < 0.67:
		box(0,h-38,1490,76,Color(RED,0.14))
		draw_dashed_line(Vector2(0,h),Vector2(1480,h),RED,3,16)
	if c.phase == "shot":
		var pt = Vector2(c.first_x(),h)
		glow(pt,23,GOLD)
		draw_line(pt,pt+Vector2(116,0),Color("fff5dd"),17,true)
		text(1110,257,"첫 포격",28,GOLD)
	else:
		for j in c.life: box(84+73*j,239,65,13,MINT)
		text(84,187,"기체 내구",23,ICE)
		for j in c.turret: box(1411+j*73,h-144,65,13,RED)
		for pt in c.rounds: glow(pt,22,RED)
	for pt in c.shots:
		draw_line(pt-Vector2(41,0),pt,MINT,8,true)
		glow(pt,6,ICE)
	sprite(DRONE,1330,h-91,360,192,0.55 if c.flash>0 else 1.0)
	ship(c.X,c.y,212,c.vy/1590)
	if c.hurt > 0.0: ring(c.X,c.y,103,Color(RED,c.hurt),8)
