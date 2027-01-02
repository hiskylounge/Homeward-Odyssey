extends "res://campaign/voyage17/bridge.gd"
## The cockpit's scan occupies a 1236 x 348 window. Props stay in place from reveal to resolution.
var landscape_time=0.
const SKY={1:"543842",2:"343459",4:"98573b",5:"325a78",7:"ac5830",9:"d6874d",14:"4d587f",
	15:"235058",17:"df8754",20:"573e40",21:"49506d",29:"5e3f66",31:"437ba3",32:"64506a"}
const DARK=Color("0d2136")
const STEEL=Color("7496a6")

func vista(id,a,t):
	var sky=Color(SKY[id])
	if id==9:
		if a==0: sky=sky.lerp(Color("131938"),t)
		elif a==1: sky=sky.lerp(Color("9c4658"),t)
	for i in 58:
		var k=i/57.
		box(-618,i*6-174,1236,6.1,sky.darkened(.72).lerp(sky,sin(k*2.06)))
	for i in 68:
		var pt=Vector2(-610+i*737%1215,-167+i*47%260)
		draw_circle(pt,1.+i%3*.4,Color(ICE,.27+.24*sin(i+landscape_time)))
	if id in [17,4,7,31,9,20,5]:
		var sun=Color("ffe7ad") if id not in [31,5] else Color("cbfaff")
		var size=57. if id!=9 else 92.*(1.-(t if a==0 else .4*t if a==1 else 0.))
		if size>1.:
			glow(Vector2(235,-55),size*.39,sun)
			draw_circle(Vector2(235,-55),size,sun)
		for j in 3:
			var points=PackedVector2Array([Vector2(-618,174)])
			for i in 61:
				points.append(Vector2(-618.+i*20.6,14.+39.*j+32.*sin(i*.4+j)+17.*cos(i*.92-j)))
			points.append(Vector2(618,174))
			draw_colored_polygon(points,sky.lerp(DARK,.35+.26*j))
		for j in 8: box(-618,127+j*6,1236,1,Color(ICE,.07))
	else:
		for n in 3:
			var p=PackedVector2Array()
			for i in 83: p.append(Vector2(-615+i*15,102+9*n+78.*pow((i-41.)/41.,2)))
			draw_polyline(p,Color(sky.lightened(.43),.38-n*.08),3.,true)

func bot(x,y,lit,lean=0.,hand=0.):
	# Feet, front plate, neck, antenna, face and two independent arm joints.
	for d in [-1,1]:
		box(x+d*24-12,y-33,24,37,DARK)
		box(x+d*24-18,y-9,36,11,STEEL)
	box(x-51,y-95,102,70,DARK,STEEL)
	box(x-38,y-89,76,47,STEEL)
	box(x-32,y-82,64,33,DARK)
	for i in 3: box(x-17+i*12,y-74,6,14,lit)
	for side in [-1,1]:
		var p=Vector2(x+side*47,y-80)
		var q=p+Vector2(side*26,29)
		var r=q+Vector2(side*34,-11-(hand if side==1 else 0.))
		draw_polyline(PackedVector2Array([p,q,r]),DARK,19.,true)
		draw_polyline(PackedVector2Array([p,q,r]),STEEL,9.,true)
		draw_circle(q,11,DARK)
		draw_circle(q,6,STEEL)
		ring(r.x,r.y,10,ICE,4)
	var yy=y-130+lean
	box(x-16,y-122,32,32,DARK)
	box(x-3,yy-59,6,38,STEEL)
	glow(Vector2(x,yy-57),4,lit)
	box(x-64,yy-15,128,39,STEEL)
	box(x-55,yy-30,110,66,Color("b6c9d1"),DARK)
	box(x-47,yy-22,94,48,DARK)
	for side in [-1,1]: glow(Vector2(x+side*19,yy+lean*.38),6.,lit)
	box(x-31,yy+30,62,4,STEEL)

func wave_line(x,y,size,col):
	var pts=PackedVector2Array()
	for i in 101:
		var h=sin(i*.36+landscape_time*5.)*sin(i*.12)*sin(i*.0314)*39
		pts.append(Vector2(x+size*i/100.,y+h))
	draw_polyline(pts,col,3.,true)

func shard(x,y,h,col):
	var a=Vector2(x,y-h)
	var b=Vector2(x-h*.33,y-h*.48)
	var c=Vector2(x+h*.31,y-h*.35)
	var d=Vector2(x-4,y)
	draw_colored_polygon(PackedVector2Array([a,b,d,c]),col)
	draw_colored_polygon(PackedVector2Array([a,b,d]),col.lightened(.6))

func weather(id):
	for i in 85:
		var p=Vector2(fposmod(i*213.-landscape_time*(380. if id!=31 else 45.),1180.)-590,fposmod(i*59.+landscape_time*(66. if id==31 else 322.),312.)-156)
		if id==31: draw_circle(p,1.4+i%3*.5,Color(ICE,.72))
		else: draw_line(p,p+(Vector2(-12,25) if id==2 else Vector2(-26,2)),Color(ICE if id==2 else GOLD,.46),2.,true)

func tableau(id,a,revealed):
	var u=clampf(timer/2.35,0.,1.)
	var t=smoothstep(0.,1.,u) if a>=0 else 0.
	var beat=sin(landscape_time*3.)
	vista(id,a,t)
	match id:
		17:
			for i in 5:
				var p=PackedVector2Array()
				for j in 68: p.append(Vector2(-609+j*18,16+i*14+3.*sin(j*.7+landscape_time*3.)))
				draw_polyline(p,Color(GOLD,.21),1.7,true)
			var retreat=t*148 if a==2 else 0.
			var light=MINT.lerp(Color("e4ff98"),t) if a==1 else Color("92c5be")
			var working=sin(landscape_time*(5.6 if a==1 else 2.8))
			var arm=25.+32.*working
			if a==0: arm=lerpf(arm,9.,smoothstep(0.,.33,u))
			bot(-121-retreat,121,light,-29.*smoothstep(.4,1.,u) if a==0 else 0.,arm)
			for i in 38:
				var x=41+i*137%293
				var h=35.+(1.-absf(x-176.)/159.)*(37+i*17%87)
				shard(x-retreat,111+i%4*6,h,Color("167fbd").lerp(MINT,(i%7)*.11))
			if a!=0 or u<.33: shard(-14-retreat,57-arm,39,BLUE)
			if a==1: glow(Vector2(-121,64),5.+absf(working)*4.,light)
		7:
			var y=8+beat*6-(112.*t if a==0 else 0.)
			sprite(TOW,-173,y-60,349,161)
			if a==0: glow(Vector2(-159,y+47),16.,Color("ff9950"))
			if a==1: wave_line(132,-48,351,MINT)
			for j in 6:
				var line=PackedVector2Array()
				for i in 76: line.append(Vector2(-600+i*16,73+j*13+sin(i*.3+landscape_time*3+j)*11))
				draw_polyline(line,Color(GOLD,.55),4.,true)
			weather(id)
		4:
			var edges=PackedVector2Array([Vector2(-205,123),Vector2(-162,-26),Vector2(-58,-94),Vector2(81,-49),Vector2(154,121)])
			draw_colored_polygon(edges,Color("413748"))
			draw_polyline(edges,STEEL,4.,true)
			for i in 6:
				var x=-118.+i*32.
				var y=64.+sin(i*.84)*29.
				glow(Vector2(x,y),3.+(4.+beat)*t if a==0 else 2.,Color("db9aff") if revealed and a!=1 else STEEL)
			if a==2: wave_line(175,-38,326,MINT)
			if a==1: shard(164+168*t,102-107*t,47,BLUE)
			if a==2: box(-618,-174,1236,348,Color(DARK,.62*t))
		2:
			if revealed:
				box(-106,-82,34,197,STEEL)
				box(-172,11,168,68,DARK,STEEL)
				glow(Vector2(-89,-86),10,RED.lerp(DARK,t) if a==1 else RED)
				var x=83.+t*130. if a==0 else 83.
				var y=19.+beat*5.+(-99.*t if a==0 else 68.*t if a==1 else 0.)
				if a!=0: draw_line(Vector2(-65,18),Vector2(x,y),GOLD,4.)
				sprite(DRONE,x-97,y-52,194,104)
				var green=a==0 and (timer<.31 or (timer>.48 and timer<.82))
				draw_circle(Vector2(x,y),21,DARK)
				glow(Vector2(x,y),14.,Color("7bffa7") if green else DARK if a in [0,1] else RED)
				if a==2: wave_line(200,-62,319,MINT)
			else: wave_line(-339,0,678,ICE)
			weather(id)
		31,20:
			var ice=id==31
			var eye=BLUE.lerp(DARK,t) if ice else GOLD
			bot(-87,114,eye,13 if ice else 3,-9 if ice else 31+beat*20)
			var x=5. if ice else 169.+(t*261 if a==1 else 0.)
			sprite(DRONE,x-72,-7,144,78)
			draw_circle(Vector2(x,32),17,DARK)
			if revealed: glow(Vector2(x,32),6.+beat*2.,MINT.lerp(DARK,t) if a==1 else MINT)
			if ice:
				weather(id)
				if a==0: box(-150,21,128,9,Color(ICE,.83*t))
			else:
				box(7,82,348,14,STEEL)
				if a==0: box(68,38,45,43,MINT,GOLD)
				draw_line(Vector2(34,-144),Vector2(373,-144),GOLD,9,true)
				glow(Vector2(200,-139),13.,GOLD)
		32:
			for j in 2:
				var x=-155+j*310
				ring(x,-78,52,GOLD,4.)
				var k=floor(landscape_time/(.91 if j==0 else 1.07))+j*21
				draw_line(Vector2(x,-78),Vector2(x,-78)+Vector2.from_angle(k*TAU/60.)*45,ICE,3.,true)
				draw_line(Vector2(x,-78),Vector2(x+19,-89),GOLD,5.,true)
				box(x-58,15,116,62,STEEL)
				box(x-69,72,138,15,GOLD)
				for dx in [-49,43]: box(x+dx,87,7,47,DARK)
				glow(Vector2(x+sin(landscape_time)*17,11),12.,GOLD)
		29:
			for i in 2:
				var x=-291+i*360
				box(x,-47,222,94,DARK,BLUE)
				for j in 6: box(x+6+j*35,-41,30,82,Color("265477"))
			draw_circle(Vector2.ZERO,71,DARK)
			ring(0,0,69,BLUE,5.)
			draw_line(Vector2.ZERO,Vector2.from_angle(floor(landscape_time)*TAU/60.-1.57)*52,GOLD,5.)
			if revealed: wave_line(-364,102,728,Color(GOLD,1.-.8*t))
		5:
			var ripples=1.-t if a in [1,2] else 1.
			for j in 10:
				var p=PackedVector2Array()
				for i in 101: p.append(Vector2(-610+12.2*i,55+j*11+sin(.3*i+j+landscape_time*2)*23*ripples))
				draw_polyline(p,Color(ICE,.66-j*.052),3,true)
			var d=1.-.97*t if a in [1,2] else 1.
			sprite(DROP,-72*d,50-155*d+beat*6,144*d,165*d,d)
			if a==0: ring(0,-21,104+beat*6,ICE,3)
		9:
			for i in 22:
				var x=-586+i*53
				var h=33+i*69%130
				box(x,88-h,46,h,DARK)
				for j in 4: box(x+8,99-h+j*15,23,4,GOLD if a!=0 else RED)
			for i in 6:
				var x=-420+i*158
				box(x,63+34*t if a==0 else 63,51,67-34*t if a==0 else 67,STEEL)
				glow(Vector2(x+24,76+34*t if a==0 else 76),5.,GOLD)
			if a==0: glow(Vector2(329,-84),10,RED)
		1:
			box(-157,-96,59,215,DARK,STEEL)
			box(-181,-74,108,17,STEEL)
			var light=GOLD.lerp(DARK,t) if a==0 else GOLD
			glow(Vector2(-128,-90),20.+16*t if a==1 else 19.,light)
			if revealed:
				for i in 2:
					sprite(TOW,85+i*181,23-i*119,143,67)
					glow(Vector2(186+i*181,61-i*119),6,RED if a==0 else MINT)
			if a==2: wave_line(-78,-47,308,GOLD)
		14:
			for i in 3: sprite(TOW,-523+i*37,-133+i*81,174,80,.27 if revealed else 1.)
			bot(57+145*t if a==2 else 57,93,RED if revealed and a not in [0,2] else ICE,0.,82.*t if a==2 else 7.)
			if a==1: shard(321,89,79,GOLD)
			if revealed and a<0: ring(57,-36,98+beat*4,RED,2.)
		15:
			sprite(TOW,-363-t*142,-94,373,171)
			glow(Vector2(-122-t*142,-27),10,RED.lerp(DARK,t) if a==0 else RED)
			for i in 10:
				var x=102+(i%5)*79+(118.*t if a==1 and i<3 else 0.)
				sprite(DRONE,x,-50+floor(i/5.)*77,67,36)
			if a==1: glow(Vector2(-318,-77),12,RED)
		21:
			for i in 2:
				var x=-297.+i*430.-i*t*139. if a==2 else -297.+i*430.
				var y=30.-i*103.*t if a==0 else 30.
				sprite(TOW,x-84,y-59,282,130)
				var light=GOLD if a==0 else (DARK if a==1 and i else RED)
				glow(Vector2(x+111,y-19),9.+beat*2.,light)
				if a==2: glow(Vector2(x-79,y+23),14,GOLD)
			if revealed and a<0: box(-48,-88,79,45,MINT,ICE)
	if revealed and a<0 and id in [2,9,14,15]:
		box(-618,-174,1236,348,Color(RED if id in [2,15] else ICE,.07+.05*beat))
	for i in [-1,1]:
		for j in [-1,1]:
			var p=Vector2(598*i,157*j)
			draw_polyline(PackedVector2Array([p-Vector2(36*i,0),p,p-Vector2(0,18*j)]),Color(MINT,.67),3.)
