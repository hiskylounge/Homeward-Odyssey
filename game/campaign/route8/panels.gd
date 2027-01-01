extends "res://campaign/route8/canvas.gd"
## The instrument display uses local coordinates inside a 700 × 540 viewport.
const STEEL = Color("54829d")
const NAVY = Color("163149")
const PALE = Color("c3deec")
const SEA = Color("21829a")

func line(x,y,u,v,colour,w=3.0):
	draw_line(Vector2(x,y),Vector2(u,v),colour,w,true)

func disk(x,y,r,colour):
	draw_circle(Vector2(x,y),r,colour,true,-1,true)

func panel_start():
	draw_set_transform(Vector2(1093,222))
	box(0,0,700,540,Color("061827f7"),Color("345870"))
	grid(5,5,688,530)
	for i in 3: ring(350,270,100+i*66,Color("4b95b02f"))
	for x in [0,700]:
		for y in [0,540]:
			line(x,y,x+(39 if x==0 else -39),y,MINT,4)
			line(x,y,x,y+(33 if y==0 else -33),MINT,4)

func unit(x,y,lit=true,rear=false):
	var eye = MINT if lit else STEEL
	line(x,y-77,x,y-110,STEEL,4)
	disk(x,y-110,7,eye)
	box(x-36,y+61,20,39,STEEL)
	box(x+16,y+61,20,39,STEEL)
	box(x-49,y-6,98,78,NAVY,STEEL)
	box(x-37,y+1,74,55,STEEL)
	line(x-41,y+17,x-78,y+45,PALE,14)
	line(x+41,y+17,x+78,y+45,PALE,14)
	box(x-61,y-83,122,76,PALE)
	box(x-56,y-78,112,67,NAVY)
	if rear:
		for j in 4: line(x-26,y-62+j*11,x+26,y-62+j*11,STEEL,4)
		return
	box(x-48,y-65,96,39,INK)
	for u in [-20,20]:
		if lit: glow(Vector2(x+u,y-45),5,eye)
		else: line(x+u-8,y-41,x+u+8,y-41,eye,4)

func pulse(x,y,r,col):
	var t = fposmod(age*0.6,1.0)
	ring(x,y,r*(1.0+t),Color(col,0.7*(1.0-t)),3)
	ring(x,y,r,col,2)
	glow(Vector2(x,y),r*0.21,col)

func diagram(id,keys,resolved):
	panel_start()
	var last = keys.back() if keys else ""
	var t = clampf(timer*0.85,0,1)
	var sweep = smoothstep(0.0,1.0,t) if resolved else 0.0
	match id:
		"30":
			var wing = PackedVector2Array([Vector2(73,365),Vector2(530,89),Vector2(625,100),Vector2(385,390),Vector2(75,454)])
			draw_colored_polygon(wing,NAVY)
			draw_polyline(wing,STEEL,5,true)
			for j in 7:
				var a = Vector2(90,374+j*10)
				var b = Vector2(519-j*23,111+j*43)
				draw_line(a,b,STEEL,2,true)
				for i in 17:
					var pt = a.lerp(b,i/17.0)
					disk(pt.x,pt.y,3,PALE)
					if resolved and absf(sweep-i/18.0)<0.12: glow(pt,5,GOLD)
			line(273,312,479,369,MINT,2)
			disk(526,386,94,INK)
			ring(526,386,94,MINT,3)
			disk(526,386,56,STEEL)
			ring(526,386,50,PALE,4)
			line(500,366,552,406,INK,10)
			line(546,360,506,412,INK,10)
			pulse(273,312,11,GOLD)
		"19":
			draw_dashed_line(Vector2(77,423),Vector2(545,423),STEEL,5,16)
			line(545,423,545,113,STEEL,4)
			line(516,141,545,110,MINT,5)
			line(574,141,545,110,MINT,5)
			var h = 318+31*sweep if last=="free" else 318+absf(sin(age*4))*6*(1-sweep)
			var u = 350+103*sweep
			unit(u,h,last!="stop",true)
			box(u-28,h+7,56,41,NAVY)
			pulse(u,h+27,13,RED if last!="stop" else STEEL)
			line(u-13,h+20,187,146,STEEL)
			disk(149,128,68,INK)
			ring(149,128,67,STEEL,4)
			disk(149,128,41,RED if last!="stop" else NAVY)
			box(133,112,32,32,INK)
			text(64,212,"등 뒤의 단추",22,PALE,170,true,HORIZONTAL_ALIGNMENT_CENTER)
		"03":
			var off = last=="cut"
			for j in 2: line(105+j*164,70,105+j*164,462,STEEL,6)
			var y = 140 if off else 140+128*sweep
			box(115,y,144,167,NAVY,PALE)
			box(129,y+12,109,141,INK,STEEL)
			line(183,y+13,183,y+151,STEEL)
			line(184,y,184,88,GOLD if not off else STEEL,5)
			line(184,88,513,88,GOLD if not off else STEEL,5)
			line(513,88,513,298,STEEL,5)
			if "reach" in keys:
				unit(491,329)
				line(404,388,552,388,STEEL,17)
			else:
				box(359,158,262,277,NAVY,STEEL)
				for j in 7: line(380,177+38*j,598,177+38*j,STEEL,6)
			if not off: pulse(390,88,13,GOLD)
		"11":
			for i in 10:
				var ang = TAU*i/10.0
				var dist = 95+sweep*141 if last=="open" else 95
				var pt=Vector2(350+cos(ang)*dist,266+sin(ang)*dist)
				glow(pt,7,STEEL if last=="take" else GOLD)
			var split = 120*sweep if last=="open" else 0
			for u in [-1,1]:
				var x = 350+u*(89+split)
				box(x-79,97,158,344,Color(NAVY,0.82),STEEL)
				for j in 6: line(x-60,135+51*j,x+60,135+51*j,STEEL,3)
			disk(350,270,60,INK)
			ring(350,270,58,MINT if last=="open" else RED,5)
			text(305,228,"0",58,ICE,90,true,HORIZONTAL_ALIGNMENT_CENTER)
			if last=="take": pulse(598,292,20,RED)
		"20":
			for j in 2:
				var x=145+410*j
				box(x-68,154,136,212,NAVY,STEEL)
				box(x-36,139,72,15,PALE)
				var charge=4 if last=="plug" else (0 if last=="report" else 1+int(sin(age*4+j*PI)>0))
				for k in 4: box(x-51,310-43*k,102,30,(MINT if charge==4 else GOLD) if k<charge else INK)
				line(x,370,350,437,STEEL,7)
			unit(350,278)
			pulse(350,437,17,MINT if last=="plug" else RED)
		"32":
			for j in 2:
				var y=98+j*181
				box(91,y,518,149,Color("21374a") if j else NAVY,STEEL)
				text(121,y+18,"도착" if j else "출발",24,DIM)
				text(121,y+62,"H – 031",38,ICE,-1,true)
				draw_dashed_line(Vector2(361,y+8),Vector2(361,y+143),STEEL,3,10)
				text(391,y+49,("+100 년" if resolved else "···") if j else "기준일",31,GOLD)
		"33":
			var left = PackedVector2Array([Vector2(78,425),Vector2(111,213),Vector2(234,99),Vector2(304,116),Vector2(319,425)])
			draw_colored_polygon(left,Color("405469"))
			draw_polyline(left,STEEL,4,true)
			box(374,119,180,306,NAVY,STEEL)
			for j in 4: disk(410+(j%2)*102,151+floori(j/2.0)*235,9,STEEL)
			for j in 7:
				var col = GOLD if j<=sweep*7 else STEEL
				line(280,186+27*j,303,171+27*j,col,5)
				line(392,186+27*j,416,199+27*j,col,5)
			line(51,430,650,430,PALE,4)
			pulse(346,275,15,GOLD)
		"04":
			for i in 3:
				var x = 142+201*i
				var y = 225+sin(float(i)*2.0)*71
				line(x-60,y+102,x+27,y-49,Color("b77655"),19)
				draw_arc(Vector2(x-73,y+97),175,4.87,6.01,34,PALE,17,true)
				for j in 3: line(x-63,395+19*j,x+60,358+19*j,STEEL,4)
			if "fly" in keys:
				for i in 4: box(55+i*153,377,119,59,INK,STEEL)
		"18":
			for j in 3:
				for i in 51:
					var h = 4+absf(sin(i*0.5))*absf(sin(i*0.19))*37
					var x=81+i*10
					line(x,151+j*116-h,x,151+j*116+h,MINT if x<81+510*fposmod(age*0.45,1.0) else STEEL,5)
			pulse(620,267,19,GOLD)
	draw_set_transform(Vector2.ZERO)

func display_visit(id,caption,keys,resolved,flags):
	if id in plates:
		illustration(id,caption)
		if id=="31" and "handed" in flags and not resolved:
			var t = smoothstep(0,1.9,timer)
			var ship_x = 1110+265*t
			if t<0.97:
				line(ship_x+50,762,1349+89*t,762,Color(GOLD,1-t),4)
			sprite(TOW,ship_x-88,714,178,82,1-t)
		if id=="21" and "tow" in flags and resolved:
			draw_dashed_line(Vector2(1192,792),Vector2(1666,792),MINT,4,13)
			glow(Vector2(1192,792),7,MINT)
			glow(Vector2(1666,792),7,MINT)
		if id=="05" and resolved and "water" in flags:
			for side in [-1,1]: pulse(1450+side*150*(1-smoothstep(0,1.4,timer)),754,17,MINT)
		if id=="09" and resolved and ("line" in flags or "exit" in flags):
			var x = 1199 if "line" in flags else 1538
			glow(Vector2(x,357),12,RED)
			for u in [-1,1]: line(x-33,357-u*33,x+33,357+u*33,RED,6)
	else:
		diagram(id,keys,resolved)
		text(1048,814,caption,27,MINT,785,true,HORIZONTAL_ALIGNMENT_CENTER)

# Preview the actual two markers while the pilot can still change their mind.
func tow_plan(method):
	panel_start()
	var high = method=="high"
	var y = 194 if high else 347
	var end = 178 if high else 198
	var label = {"voice":"후미 구령에 맞춰 상승","high":"좁은 입구부터 높은 길로","tension":"줄이 당길 때 상승","burst":"첫 표지 뒤 한 번 분사","beep":"표지음에 맞춰 상승","cancel":"연결 전으로 돌아가기"}[method]
	text(39,32,"수로     /     표지 두 곳",25,MINT,-1,true)
	for marker in [[280,y,42 if high else 66,"1"],[551,end,68,"2"]]:
		var x=marker[0]
		var h=marker[1]
		var r=marker[2]
		line(x,82,x,h-r-14,STEEL,18)
		line(x,h+r+14,x,453,STEEL,18)
		ring(x,h,r,GOLD,4)
		text(x-32,h-26,marker[3],34,ICE,64,true,HORIZONTAL_ALIGNMENT_CENTER)
	var path = PackedVector2Array([Vector2(63,283),Vector2(194,y),Vector2(330,y),Vector2(475,end),Vector2(650,end)])
	for j in 4:
		draw_dashed_line(path[j],path[j+1],Color(MINT,0.54),3,11)
	var stage = fposmod(age*0.86,4.0)
	var pt = path[int(stage)].lerp(path[int(stage)+1],fposmod(stage,1.0))
	glow(pt,8,MINT)
	sprite(TOW,24,253,107,55)
	if method=="burst": glow(Vector2(351,y+16),11,GOLD)
	text(39,470,label,27,ICE,-1,true)
	draw_set_transform(Vector2.ZERO)
	text(1048,810,"견인 준비    /    "+("공통 표지음" if method=="beep" else "미연결" if method=="cancel" else "◆ 장치 사용"),25,MINT,785,true,HORIZONTAL_ALIGNMENT_CENTER)

func convoy():
	panel_start()
	line(85,151,615,151,STEEL,4)
	line(85,407,615,407,STEEL,4)
	for i in 2:
		var x=197+303*i
		var y=337-124*i
		ring(x,y,63,Color(MINT,0.46),3)
		text(x-53,y-27,str(i+1),37,ICE,106,true,HORIZONTAL_ALIGNMENT_CENTER)
		pulse(x,151,13,MINT)
	line(253,261,441,271,GOLD,3)
	glow(Vector2(253+188*fposmod(age,1.0),266),4,GOLD)
	sprite(TOW,98,202,205,103)
	sprite(SCOUT,390,194,235,157)
	draw_set_transform(Vector2.ZERO)
	text(1070,814,"인계소    /    도착등 두 개",27,MINT,785,true,HORIZONTAL_ALIGNMENT_CENTER)

func finale(kind):
	var dark = kind=="다크"
	var pt = Vector2(1458,504)
	var radius = 245.0+14*smoothstep(0.0,3.0,timer)
	for i in 15:
		disk(pt.x,pt.y,radius+i*4,Color("499cf50b"))
	disk(pt.x,pt.y,radius,Color("12375e"))
	# Orthographic surface strips with a terminator, coast and cloud bands.
	for i in range(-64,65):
		var h = i/65.0
		var span = sqrt(1-h*h)
		var lo = pt.x-span*radius
		var lat = asin(h)
		var y = pt.y+h*radius
		var color = Color("245f99").lerp(Color("39c3d2"),(1.0-h)*0.23)
		line(lo,y,pt.x+span*radius,y,color,4.5)
		for j in 3:
			var seed = lat*7.0+j*7.31
			var mid = -0.83+0.91*j+0.22*sin(seed*0.69)+0.06*cos(seed*3.5)+0.04*sin(age*0.31)
			var half = 0.24+0.14*sin(seed*1.3)+0.1*sin(seed*4.3)-0.21*absf(h)
			if half>0 and cos(seed*0.76)>-0.53:
				line(pt.x+sin(mid-half)*radius*span,y,pt.x+sin(mid+half)*radius*span,y,Color("5daba1"),4.5)
		var m = pt.x+span*radius*(0.19+0.21*cos(lat*3.0)-0.22*h)
		line(m,y,pt.x+span*radius,y,Color("021431b5") if not dark else Color("1e0f23c5"),4.6)
		if i%4==0 and absf(h)<0.8:
			glow(Vector2(lerp(m,pt.x+span*radius,0.07+fposmod(i*0.719,0.81)),y),1.8,GOLD)
	for i in 10:
		draw_arc(pt+Vector2(0.0,-50+i*11),radius*(0.5+0.035*i),3.63+i*0.29,4.22+i*0.29,27,Color("d5f6ff77"),4,true)
	ring(pt.x,pt.y,radius+3,Color("7eb5e5"),3)
	draw_arc(pt,radius+3,2.57,4.52,72,MINT,7,true)
	if dark:
		for i in 26:
			var x = 1170+fposmod(79*i+timer*18,570.0)
			var y = 193+fposmod(i*933.0,342.0)
			var r = 8.0+i%5*2.0
			draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x+r,y-r),Vector2(x+1,y+r)]),INK)
			glow(Vector2(x,y),2.5,RED)
	elif kind=="노멀":
		disk(1266,687,103,INK)
		ring(1266,687,103,GOLD,8)
		ring(1266,564,17,GOLD,6)
		for i in 12:
			var d=Vector2.RIGHT.rotated(i*TAU/12.0)
			draw_line(Vector2(1266,687)+d*79,Vector2(1266,687)+d*94,GOLD,4,true)
		line(1266,687,1266,626,PALE,4)
		line(1266,687,1312,716,GOLD,6)
	elif kind=="진":
		var wave = fposmod(timer*0.27,1)
		ring(pt.x,pt.y,radius+wave*95,Color(MINT,1-wave),3)
		glow(pt+Vector2(-radius,-18),11,ICE)
	if kind!="노멀": ship(1181+sin(age*0.47)*16,680+sin(age)*9,248,-0.34)

func wave_view(measured):
	panel_start()
	for i in 8:
		var y = 83+i*54
		text(39,y-14,"%02d"%(i+1),20,DIM)
		var gap = 396.0 if measured else 324.0+sin(i*7.3+age*0.54)*119.0
		var path = PackedVector2Array()
		for x in range(92,656,3):
			var amp=0 if absf(x-gap)<38 else 5+sin(x*0.076-i)*12
			path.append(Vector2(x,y+amp*cos(age*1.5+x*0.31)))
		draw_polyline(path,MINT if measured else STEEL,2,true)
		line(gap,y-8,gap,y+8,GOLD,3)
	draw_set_transform(Vector2.ZERO)
	text(1093,810,"동일한 간격" if measured else "귀환 주파수   /   8개 파형",26,MINT,700,true,HORIZONTAL_ALIGNMENT_CENTER)
