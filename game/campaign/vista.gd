extends Control
# Read-only scene illustration. All coordinates use a 480 x 270 design grid.
const INK=Color("090f22")
const MINT=Color("8effef")
const GOLD=Color("ffbf72")
const RED=Color("ff655c")
const ICE=Color("e3f5ff")
const WORLDS=["58dbc6","eb865e","9893ff","ffc57c","62bcf6","de7db7"]
var rng=RandomNumberGenerator.new()
var age=0.0
var kind=""
var index=0
var accent=MINT
var globe
var crew=false
var action=""
var reward=0
var resource=-1
var hostile=false
var serial=0
var ending=""
var flight=""
var terrain=""
var fast=false
var map_intro=false
var scene_id=""
var device=0
var outcome=0
var cinematic=false
var decision=false
var answer=-1
var beat=0
var speaking=false

func _init(style,s={},motion=""):
	kind=style
	action=motion
	size=Vector2(480,270)
	scale=Vector2(4,4)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var r=s.get("run",{})
	var id=s.get("node","")
	scene_id=id
	if motion=="result" and not s.log.is_empty(): outcome=1 if s.log[-1].success else -1
	serial=int(r.get("jumps",0))
	crew=s.get("flags",{}).get("together",false)
	resource=int(s.get("planet",-1))
	ending=r.get("ending","")
	if ending: crew=false
	flight=r.get("mode","")
	if motion=="return": reward=s.log[-1].get("gain",0)
	# Only use the current or previously visited planet. Never read pending offers.
	var current=r.get("destination","") if id!="CROSS" else ""
	if not current and serial and id!="CROSS":
		for i in range(s.log.size()-1,-1,-1):
			var source=s.log[i].node
			if source.contains("막-S") and source!="4막-S71":
				current=source
				break
	index=int(current.right(2)) if current else 0
	terrain=biome(index)
	if ending=="rock": terrain="crystal"
	elif ending=="machine": terrain="city"
	elif ending=="true": terrain="sea"
	if style=="story":
		if id.begins_with("LEG") and motion=="return": kind="surface"
		elif id.begins_with("P0"): kind="sand"
		elif id=="CROSS": kind="cross"
		elif id.begins_with("END-") or id=="SUMMARY": kind="ending"
		elif id in ["A2-01","A2-02","A2-03","A2-03J"]: kind="meeting"
		elif id.begins_with("A5-"): kind="home"
		elif id in ["CONTACT","COMMS","E01","E02","E03"]: kind="radio"
		elif id=="4막-S71": kind="surface"; terrain="lab"
		elif id in ["A4-01","A4-02","A4-09","A4-10","A4-11"]: kind="fleet"
		elif id=="A4-03": kind="surface"; terrain="lab"
		elif id=="A4-12": kind="home"
		elif id.contains("막-S"): kind="surface"
		elif id.begins_with("A4-"): kind="city"; terrain="city"
		elif id.begins_with("A3-"): kind="echo"
	hostile=kind=="cross" or terrain=="battle" or ending in ["bad","dark"]
	accent=Color(WORLDS[(index+serial*3)%WORLDS.size()])
	if kind in ["home","title"] or ending in ["normal","true"]: accent=Color("50bafa")
	if hostile: accent=RED
	if kind=="sand": accent=Color("ba90f9")
	globe=make_globe()
	if DisplayServer.get_name()=="headless": set_process(false)

func biome(n):
	if n in [5,6,39,60]: return "sea"
	if n in [4,10,33,58,84]: return "crystal"
	if n in [1,8,14,27,28,29,59,80]: return "relay"
	if n in [2,7,16,20,42,43,44,45,46,57,65,66,68,69,73,78,79,85]: return "battle"
	if n in [35,37,38,41,48,49,51,53,61,71,72,74,75,76]: return "lab"
	return "city"

func _process(delta):
	if map_intro:
		if get_parent().freeze<=0:
			queue_free()
			return
		age=(108-get_parent().freeze)/60.0
	else: age+=delta
	queue_redraw()

func make_globe():
	return globe_texture(index,accent)

func globe_texture(world,tint):
	if DisplayServer.get_name()=="headless" or kind=="cross" or ending=="bad": return null
	var noise=FastNoiseLite.new()
	noise.seed=117+world
	noise.frequency=0.029
	noise.fractal_octaves=4
	var img=Image.create(160,160,false,Image.FORMAT_RGBA8)
	for y in 160:
		for x in 160:
			var u=(x-79.5)/80.0
			var v=(y-79.5)/80.0
			var q=1-u*u-v*v
			if q<=0: continue
			var z=sqrt(q)
			var a=asin(v)*66
			var b=atan2(u,z)*66
			var h=noise.get_noise_2d(b,a)
			var cloud=noise.get_noise_2d(b+331,a*2.8+h*18)
			var base=tint.darkened(0.28) if h<0 else tint.lightened(0.18)
			if kind=="home" or ending in ["normal","true"]:
				base=Color("398add") if h<0.06 else Color("76c69c")
			if cloud>0.21 or abs(v)>0.92: base=base.lerp(ICE,0.72)
			var lit=clampf(-u*0.6-v*0.72+z*0.26,0,1)
			var c=INK.lerp(base,0.06+floor(lit*10)*0.094)
			if lit==0 and h>0 and cloud>0.29 and (x*7+y*13)%9==0: c=GOLD
			c=c.lerp(tint,pow(1-z,3)*0.85)
			img.set_pixel(x,y,c)
	return ImageTexture.create_from_image(img)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func poly(points,c):
	var p=PackedVector2Array()
	for i in range(0,points.size(),2): p.append(Vector2(points[i],points[i+1]))
	draw_colored_polygon(p,c)

func beam(p,c,r):
	for n in [5,3,2]: draw_circle(p,r*n,Color(c,0.065))
	draw_circle(p,r,c)

func sky():
	rng.seed=409+index
	for i in 54:
		var glow=pow(sin(PI*i/54.0),3)
		box(0,i*5,480,5,INK.lerp(accent,0.19*glow))
	for i in 145:
		var x=rng.randf_range(0,500)
		var y=121+sin(x*0.015)*48+rng.randfn(0,22)
		draw_circle(Vector2(x,y),rng.randf_range(5,46),Color(accent,0.018))
	for i in 330:
		var x=fposmod(rng.randf()*480-age*(1+i%4),480)
		var y=rng.randf()*270
		var light=Color(ICE,0.46+0.34*sin(age*2+i))
		box(x,y,1,1,light)
		if i%23==0:
			box(x-1,y,3,0.7,light)
			box(x,y-1,0.7,3,light)
		if fast: box(x,y,12+i%29,0.5,Color(MINT,0.45))

func planet(p,r,ring=false):
	if not globe: return
	for n in [1.18,1.1,1.05,1.02]: draw_circle(p,r*n,Color(accent,0.1))
	if ring:
		draw_set_transform(p,-0.29,Vector2(1,0.23))
		for i in range(128,174,6):
			draw_arc(Vector2.ZERO,r*i/100.0,PI,TAU,80,Color(ICE,0.24),3.6)
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect(globe,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false)
	draw_arc(p,r,-3.05,-0.58,90,Color(ICE,0.77),1)
	if ring:
		draw_set_transform(p,-0.29,Vector2(1,0.23))
		for i in range(128,174,6):
			draw_arc(Vector2.ZERO,r*i/100.0,0,PI,80,Color(ICE,0.29),3.6)
		draw_set_transform(Vector2.ZERO)

func ship(p,k,angle=0.0,power=true):
	draw_set_transform(p,angle,Vector2.ONE*k)
	if power:
		var plume=32+4*sin(age*31)+(32 if fast else 0)
		poly([-19,-4,-plume-16,0,-19,4],Color("3383c4"))
		poly([-19,-3,-plume,0,-19,3],MINT)
		beam(Vector2(-21,0),MINT,2.4)
	poly([-18,-4,-26,-19,-17,-18,4,-5,8,7,-21,15,-15,5],Color("394767"))
	poly([-19,-6,-24,-18,-17,-17,-7,-8],Color("ed7152"))
	poly([-21,-6,2,-9,14,-6,29,2,22,6,-20,7],Color("8093af"))
	poly([-19,-6,2,-9,15,-5,29,2,-16,1],ICE)
	poly([0,-8,10,-9,21,-3,7,-3],INK)
	poly([3,-8,10,-8,16,-5,7,-5],MINT)
	poly([-2,0,11,2,-9,15,-24,15],Color("ccddeb"))
	poly([-13,8,-4,8,-9,15,-20,15],Color("ea7050"))
	box(-23,-5,6,10,Color("526380"))
	box(-24,-4,2,8,MINT if power else RED)
	box(-12,-4,7,2,Color("d35f43"))
	beam(Vector2(23,2),GOLD,1)
	draw_set_transform(Vector2.ZERO)

func robot(p,k):
	draw_set_transform(p,0,Vector2.ONE*k)
	var blink=sin(age*2.3)>0.96
	for dx in [-12,12]:
		box(dx-4,11,8,23,Color("536080"))
		box(dx-6,30,12,5,INK)
		box(dx*1.8-4,-5,8,22,Color("e38a51"))
		box(dx*1.8-4,10,8,8,Color("455076"))
	box(-17,-10,34,29,Color("a1b2c9"))
	box(-12,-7,24,22,Color("34415d"))
	beam(Vector2(0,5),GOLD,3)
	box(12,-41,2,17,Color("62769d"))
	beam(Vector2(13,-41),RED,1.4)
	box(-21,-31,42,23,ICE)
	box(-18,-28,36,17,INK)
	box(-24,-25,5,12,Color("dc7448"))
	box(19,-25,5,12,Color("dc7448"))
	for dx in [-8,8]: box(dx-2,-22,4,1 if blink else 7,MINT)
	draw_set_transform(Vector2.ZERO)

func pilot(p):
	draw_set_transform(p,0,Vector2.ONE)
	box(-7,-14,5,14,INK)
	box(3,-14,5,14,INK)
	box(-9,-27,18,19,Color("d26540"))
	box(-13,-27,8,19,Color("687491"))
	draw_circle(Vector2(0,-33),11,ICE)
	box(-6,-38,16,10,INK)
	box(-4,-37,12,2,MINT)
	box(7,-23,6,11,ICE)
	draw_set_transform(Vector2.ZERO)

func mountains():
	rng.seed=256+index
	for layer in 3:
		var color=accent.lerp(INK,0.56+layer*0.18)
		var y=184+layer*23
		for i in 25:
			var x=i*22-10
			var top=y-rng.randf_range(8,49)
			poly([x-40,y,x,top,x+41,y],color)
			poly([x-40,y,x,top,x-7,y],color.lightened(0.06))
		box(0,y,480,270-y,color)

func towers():
	rng.seed=417+index
	for i in 35:
		var x=220+i*8
		var h=rng.randi_range(22,87)
		box(x,207-h,10,h,Color("1b2341"))
		box(x,207-h,1,h,accent)
		if i%4==0: box(x+3,192-h,1,16,INK)
		for j in range(0,h-5,6):
			if rng.randf()<0.6: box(x+3,211-h+j,4,1,GOLD)

func crystal(x,y,h):
	poly([x-9,y,x-12,y-h*0.54,x+3,y-h,x+12,y-h*0.42,x+7,y],accent)
	poly([x-9,y,x+3,y-h,x+7,y],accent.darkened(0.45))
	draw_line(Vector2(x+3,y-h),Vector2(x+12,y-h*0.42),ICE,1.4)
	beam(Vector2(x+3,y-h),accent,2)

func surface():
	planet(Vector2(387,80),63,index%2==0 and not ending)
	mountains()
	match terrain:
		"sea":
			box(0,171,480,57,accent.darkened(0.54))
			for i in 58: box(254+fposmod(i*47+age*6,220),172+i%43,4+i%17,1,Color(ICE,0.38))
		"city": towers()
		"lab":
			for x in [307,371,435]:
				box(x-22,95,44,110,Color("142240"))
				box(x-18,104,36,91,Color(accent,0.43))
				box(x-17,104,3,91,accent)
				box(x-23,95,46,5,ICE)
				for i in 23:
					var t=i*0.38+age
					draw_circle(Vector2(x+9*sin(t),119+3*i),2,MINT)
					draw_circle(Vector2(x-9*sin(t),119+3*i),1.5,GOLD)
		"relay":
			poly([378,209,390,87,398,87,410,209],INK)
			for i in 8: box(387-i,99+13*i,14+i*2,3,accent)
			beam(Vector2(394,85),GOLD,4)
			for i in 3:
				var f=fposmod(age*0.57+i/3.0,1)
				draw_arc(Vector2(394,85),6+f*59,0,TAU,64,Color(GOLD,1-f),1)
		"crystal":
			for i in 8: crystal(277+i*28,209,35+(i*31+index)%83)
		"battle":
			for i in 5:
				ship(Vector2(465-i*25-fmod(age*12,40),89+i%3*23),0.38,PI)
				var x=460-fmod(age*135+i*67,187)
				box(x,92+i%3*23,12,1,GOLD)
	box(0,214,480,56,INK)
	box(0,214,480,2,accent)
	for i in 16: box(i*32,225,16,2,Color("2b3950"))
	if ending=="true":
		for i in 38:
			box(i*13,136+sin(i*6.1)*4,14,60,Color("236580"))
			box(i*13,138+sin(i*6.1)*4,12,1,Color("74d7da"))
		pilot(Vector2(283,166))
		return
	if ending=="machine": robot(Vector2(357,178),1.02)
	elif action!="return" and (action not in ["land","arrive"] or age>1.1):
		pilot(Vector2(353+minf(0,age-1.6)*16 if action in ["land","arrive"] else 353,214))
	if (crew or kind=="meeting") and action!="return":
		robot(Vector2(409,184+sin(age*2)),0.85)
	if kind=="landing":
		for i in resource+1: crystal(428+i*19,214,28+10*i)
	var f=smoothstep(0.0,1.45,age) if action in ["arrive","land","return"] else 1.0
	var p=Vector2(303,192)
	if action=="return": p=p.lerp(Vector2(388,66),f)
	else: p=Vector2(239,42).lerp(p,f)
	if action!="return" and f>0.84:
		for x in [-12,11]:
			draw_line(p+Vector2(x,5),p+Vector2(x,22),Color("657599"),2)
			box(p.x+x-4,p.y+20,8,2,ICE)
	ship(p,0.96,-0.24 if action=="return" else 0.2*(1-f),f<1 or action=="return")
	if action=="return":
		for i in reward:
			beam(p+Vector2(-27-i*12,13+sin(age*5+i)*4),GOLD,3)

# One silent shot for the flight from the planet, the swarm and the empty sky.
func fleet():
	var distance=smoothstep(0,4,age) if scene_id=="A4-10" else 1.0
	var center=Vector2(365 if decision else 241,97)
	planet(Vector2(-40,154),119)
	var alone=scene_id=="A4-11"
	var passing=scene_id=="A4-10"
	var k=lerpf(2.2,0.46,distance) if passing else (0.55 if alone else 1.15)
	if not alone:
		if scene_id in ["A4-01","A4-09","A4-02"]:
			for i in 8:
				var x=fposmod(i*71+age*(34+i*4),550)-30
				ship(Vector2(x,37+i*19+sin(i+age)*5),0.26+i*0.04)
				if scene_id=="A4-09":
					box(x+24,40+i*19,18,1,GOLD)
					beam(Vector2(x+26,40+i*19),GOLD,1)
		if scene_id!="A4-01":
			for i in (74 if passing else 12):
				var x=523-fposmod(i*177+age*(43+i%8*9),562)
				var y=fposmod(i*71,196)
				var deflect=1-smoothstep(0,108,absf(x-center.x))
				var offset=deflect*(23+16*k)*(-1 if y<center.y else 1)
				var length=(9+i%7)*k
				y+=offset
				poly([x-length,y,x+length,y-length*0.43,x+length*0.38,y,x+length,y+length*0.43],INK)
				beam(Vector2(x-length*0.4,y),RED,0.86*k)
	ship(center,k,0.04*sin(age),not (passing or alone))

func space():
	var bad=ending=="bad"
	if kind!="cross" and not bad:
		planet(Vector2(397,132),100,kind in ["title","echo","story"] or ending=="rock")
	if kind=="cross" or bad:
		for i in 32:
			var x=fposmod(490-i*149-age*(6+i%7*4),500)
			var y=fposmod(i*61,270)
			if flight=="SHOOTING" and not bad:
				box(x,y,13,1.3,RED)
				beam(Vector2(x,y),GOLD,1.3)
			else:
				var radius=2+i%10
				draw_circle(Vector2(x,y),radius,Color("704556"))
				draw_circle(Vector2(x+2,y+1),radius*0.87,Color("352634"))
	var t=smoothstep(0,1.3,age) if action=="depart" else 1.0
	var p=Vector2(229+119*t,146-23*t+sin(age*1.3)*4)
	if bad: p.y+=minf(age,6)*5
	ship(p,1.58,0.5 if bad else -0.15,not bad)
	if ending=="dark":
		for i in 24:
			var x=265+fposmod(i*83+age*8,210)
			var y=36+i*7.6
			poly([x-16,y-6,x,y,x-17,y+6,x-10,y],INK)
			beam(Vector2(x-6,y),RED,1)
	elif ending=="exp":
		for side in [-1,1]:
			var gap=65-38*smoothstep(0,2,age)
			var anchor=p+Vector2(8,side*gap)
			draw_line(Vector2(482,120+side*76),anchor,Color("566886"),13)
			draw_circle(anchor,8,ICE)
			beam(anchor,RED,3)
	if kind=="radio" or kind=="echo":
		for i in 90:
			var h=3+abs(sin(i*0.21+age*3)*sin(i*1.3+age))*22
			box(272+i*2,(149 if cinematic else 210)-h,1,h*2,MINT if kind=="radio" else GOLD)
	if crew and not ending and kind!="cross": robot(Vector2(439,(141 if cinematic else 211)+sin(age)),0.75)
	if bad:
		for i in 35:
			var dt=fposmod(age+i*0.16,1.6)
			beam(p+Vector2(-37-dt*23,-16+dt*(i%15-10)),Color(GOLD,1-dt/1.6),1.2)

func _draw():
	fast=action in ["depart","arrive"] and age<0.64
	sky()
	if kind=="fleet": fleet()
	elif cinematic and scene_id in ["A4-05J","A4-06J","A4-07"]: window_scene()
	elif cinematic and scene_id in ["A3-05","A3-06","A3-06b"]: square()
	elif kind=="meeting" and cinematic: encounter()
	elif kind=="sand": desert()
	elif kind in ["surface","meeting","landing","city"] or ending in ["machine","rock","true"]:
		surface()
	else: space()
	if outcome and age<1.6:
		var center=Vector2(354,143)
		for i in 20:
			var dir=Vector2.from_angle(TAU*i/20)
			var a=center+dir*(16+age*68)
			draw_line(a,a+dir*9,Color(MINT if outcome>0 else RED,1-age/1.6),1.5)
	if map_intro:
		return
	if cinematic:
		if scene_id in ["A5-01","A3-PHOTO"]: watch(Vector2(148,104))
		if ending in ["normal","true"]:
			if ending=="true":
				poly([78,180,94,94,118,76,159,102,184,184],Color("41506d"))
				for i in 4: box(104+16*i,78-3*i,13,65,ICE)
			else:
				box(0,151,480,33,INK)
				box(0,151,480,2,Color("50667d"))
			watch(Vector2(95,117))
		if decision:
			box(0,0,203,270,Color(INK,0.96))
			for x in range(203,304):
				box(x,0,1,270,Color(INK,0.96*(1-smoothstep(240,304,x))))
		var top=roundi(-position.y/4.0)
		for i in 42: box(0,top+i,480,1,Color(INK,0.82*(42-i)/42))
		return
	if fast and kind=="surface":
		box(0,0,480,270,Color(ICE,0.27*(1-age/0.64)))
	if scene_id=="A5-01": watch(Vector2(393,196))
	box(0,0,201,270,Color(INK,0.96))
	for i in 80: box(201+i,0,1,270,Color(INK,0.96-i*0.012))

func watch(p):
	draw_set_transform(p,-0.19,Vector2.ONE)
	draw_arc(Vector2(0,-42),7,0,TAU,32,GOLD,3)
	draw_circle(Vector2.ZERO,39,GOLD)
	draw_circle(Vector2.ZERO,36,INK)
	for i in 12:
		var d=Vector2.from_angle(i*PI/6)
		draw_line(d*29,d*33,GOLD,1.4)
	draw_line(Vector2.ZERO,Vector2(-17,-13),ICE,2)
	draw_line(Vector2.ZERO,Vector2(8,-23),ICE,2)
	draw_circle(Vector2.ZERO,3,GOLD)
	draw_circle(Vector2(70,3),38,GOLD)
	draw_circle(Vector2(70,3),34,Color("634660"))
	for x in [55,84,70]:
		var y=8 if x==70 else -5
		var c=GOLD if x==70 else ICE
		draw_circle(Vector2(x,y),6,c)
		box(x-6,y+7,12,14,c)
	if scene_id=="A3-PHOTO" and beat>0:
		# Touch the adult on the left, keeping all three faces visible.
		var hand=Vector2(55,8+maxf(0,14-age*16))
		draw_line(hand+Vector2(-15,85),hand,INK,15)
		draw_line(hand+Vector2(-15,85),hand,Color("efb08b"),10)
		draw_circle(hand,5,Color("ffd1ac"))
		box(35,44,43,54,Color("c47c69"))
	draw_set_transform(Vector2.ZERO)

func desert():
	planet(Vector2(424,72),38)
	mountains()
	for i in 4:
		for x in range(0,480,3):
			var y=162+i*26+sin(x*0.027+i*2)*11
			box(x,y,3,270-y,accent.lerp(INK,0.39+i*0.155))
	for i in 67:
		box(fposmod(i*67-age*42,480),155+i*31%90,2+i%6,0.6,Color(ICE,0.33))
	if scene_id in ["P01","P04"]:
		ship(Vector2(377,127),1.85,0.21,false)
		watch(Vector2(339,191))
	else:
		pilot(Vector2(314,210))
		if scene_id=="P02": watch(Vector2(108,148))
		if scene_id=="P03-RUN": ship(Vector2(418,146),0.55,0.1,false)
		if scene_id.begins_with("P03") and scene_id!="P03-RUN":
			box(367,185,48,25,Color("485878"))
			box(367,186,48,3,ICE)
			box(388,186,6,9,GOLD)
			if scene_id=="P03":
				box(367,176,48,10,Color("819ac1"))
			else:
				box(367,163,48,21,INK)
				box(367,179,48,3,MINT)
				var p=Vector2(391,135+3*sin(age*2))
				beam(p,MINT,6)
				draw_set_transform(p,0,Vector2.ONE)
				match device:
					0:
						for i in 7:
							var h=5+abs(sin(i+age*2))*12
							box(-14+i*4,-h,2,h*2,ICE)
					1:
						draw_arc(Vector2.ZERO,18,0,TAU,48,ICE,2)
						poly([-10,13,-4,-3,11,-15,4,3],GOLD)
					2:
						for i in 3: draw_arc(Vector2.ZERO,8+i*5,age+i,age+i+4,32,MINT,2)
					3: ship(Vector2.ZERO,0.7,-0.6)
				draw_set_transform(Vector2.ZERO)

# From inside the cockpit. The same hand gesture returns at the lab window.
func encounter():
	var alert=scene_id=="A2-03" and beat>0
	var lit=RED if alert else MINT
	var dx=119 if decision else 0
	var x=240+dx
	var y=(124 if decision else 110)+sin(age*1.7)*1.5
	var silent=answer==2
	if silent: y+=minf(age*20,26)
	# Receding service bay and running lights.
	box(0,0,480,225,Color("111b31"))
	for i in 7:
		var inset=i*22
		box(inset,18+i*6,480-inset*2,194-i*10,Color("202f48").lerp(INK,i/7.0))
		for side in [inset,474-inset]:
			box(side,33+i*6,6,143,Color("35465e"))
			box(side+1,41+i*6,2,42,Color(lit,0.55))
			beam(Vector2(side+2,106+i*6),lit,1.9)
		box(55+inset,22+i*6,370-inset*2,1,Color("516481"))
	for i in 13:
		var left=i*41
		draw_line(Vector2(240,113),Vector2(left,200),Color("354962"),1)
	if alert:
		for i in 3:
			var guard_x=57+i*34+sin(age+i)*4
			box(guard_x,104-i*5,22,18,Color("101426"))
			box(guard_x-2,123-i*5,26,31,Color("1e2a3c"))
			beam(Vector2(guard_x+10,113-i*5),RED,3)
		box(0,0,480,180,Color(RED,0.055+0.04*sin(age*5)))
	if scene_id=="A2-01" and beat==0:
		var floor_y=156-49*(1-smoothstep(0,0.52,age))
		for foot in [166,294]:
			var floor_line=floor_y if foot==166 else 140
			box(foot-22,-10,44,floor_line,Color("586c83"))
			box(foot-13,-10,26,floor_line,Color("354563"))
			box(foot-30,floor_line-48,60,21,Color("9daec2"))
			box(foot-28,floor_line-32,56,5,Color("db7540"))
			box(foot-49,floor_line-19,82,19,Color("859cb0"))
			box(foot-50,floor_line-4,84,6,INK)
			beam(Vector2(foot-38,floor_line-13),GOLD,2)
	else:
		# Ceramic casing, recessed face, scratched amber panels.
		var k=0.89 if decision else 1.0
		draw_set_transform(Vector2(x,y),-0.12 if silent else 0.025*sin(age*1.3),Vector2.ONE*k)
		box(-25,6,50,38,Color("344763"))
		box(-11,7,22,29,INK)
		poly([-76,96,-68,40,-32,24,32,24,68,40,76,96],Color("8199ae"))
		poly([-48,87,-44,32,44,32,48,87],Color("2a3d53"))
		box(-34,39,68,38,INK)
		for side in [-1,1]:
			box(side*63-14,40,28,29,Color("d76d3b"))
			box(side*63-14,40,28,5,GOLD)
			box(side*59-6,-35,12,36,Color("60728b"))
			box(side*64-5,-31,10,23,Color("df7e44"))
		beam(Vector2(0,56),GOLD if not silent else Color("35293a"),7)
		box(37,-79,3,36,Color("829eb1"))
		beam(Vector2(38,-79),RED if alert else GOLD,2.8)
		poly([-58,-45,-47,-56,46,-56,58,-44,58,6,46,19,-46,19,-58,6],Color("98acbf"))
		poly([-58,-45,-47,-56,46,-56,58,-44,58,-13,-58,-13],Color("d2e2e4"))
		box(-47,-56,93,3,ICE)
		box(-51,-40,102,49,Color("34425d"))
		box(-48,-38,96,44,Color("071326"))
		box(-47,-36,94,2,Color("436181"))
		box(-40,-49,24,5,Color("e87942"))
		for j in 3: box(28+j*5,-49,3,5,Color("627992"))
		for eye in [-21,21]:
			var h=2 if silent or sin(age*2.9)>0.974 else 16
			var glow=Color("426376") if silent else MINT
			beam(Vector2(eye,-17),Color(glow,0.21),5)
			box(eye-5,-17-h*0.5,10,h,glow)
		if speaking and not silent:
			for j in 9:
				var amp=1+abs(sin(age*9+j*2.5))*3
				box(-12+j*3,0-amp,2,amp,MINT)
		if (scene_id=="A2-01" and beat>0) or (scene_id=="A2-03" and answer==-1):
			var lift=14*(1-smoothstep(0,0.6,age))
			box(-96,-8+lift,22,72,Color("586980"))
			box(-100,14+lift,30,15,Color("dd773c"))
			box(-102,-15+lift,34,28,Color("a9bfd1"))
			for j in 4: box(-102+j*9,-32+lift-5*sin(j),6,22,ICE)
			box(-71,-6+lift,10,7,ICE)
		draw_set_transform(Vector2.ZERO)
		if (scene_id=="A2-02" and beat>=2) or (scene_id=="A2-03" and not decision):
			var origin=Vector2(364,79)
			for radius in [20,36,53]:
				draw_arc(origin,radius,0,TAU,60,Color(MINT,0.35),0.65)
			for j in 4:
				var dot=origin+Vector2.from_angle(j*2.25+age*0.13)*(13+j*11)
				beam(dot,GOLD if j==3 else MINT,2 if j==3 else 1.2)
			beam(origin,GOLD,3)
	# Window and dashboard.
	for side in [0,1]:
		draw_set_transform(Vector2(side*480,0),0,Vector2(1-2*side,1))
		poly([0,0,62,0,27,147,0,184],INK)
		poly([52,0,59,0,24,140,17,140],Color("425979"))
		box(0,153,84,42,INK)
		for i in 5: box(16+i*11,159,7,3,lit if i<3 else Color("36485a"))
	draw_set_transform(Vector2.ZERO)
	poly([0,165,104,144,159,157,320,157,373,144,480,165,480,270,0,270],INK)
	for i in 9:
		box(92+7*i,158,4,8+5*sin(i+age),Color("3c6175"))
	for i in 5:
		var amount=3+maxi(answer,0)
		box(322+i*13,158,10,5,GOLD if scene_id=="A2-03" and i<amount else Color("39506a"))

func square():
	planet(Vector2(131,94),55)
	mountains()
	for i in 11:
		var x=i*49
		var height=43+int(22*sin(i*11))
		box(x,152-height,44,height,Color("303c56"))
		for w in 4: box(x+4+w*10,157-height,5,8,GOLD)
	box(0,153,480,117,Color("172234"))
	for i in 2:
		var x=278+i*68
		if i==0: robot(Vector2(x,122),0.9)
		else:
			box(x-10,126,7,28,INK)
			box(x+3,126,7,28,INK)
			poly([x-17,134,x-12,106,x+10,102,x+18,134],Color("bf6548"))
			draw_circle(Vector2(x-3,98),12,Color("eaaa83"))
			poly([x-16,97,x-12,87,x,82,x+10,88,x+10,103,x+3,102,x,94],ICE)
			box(x-12,98,4,2,INK)
			box(x-14,103,11,4,ICE)
			draw_line(Vector2(x-10,114),Vector2(x-26,125+sin(age)*2),GOLD,5)
	if scene_id=="A3-05":
		box(290,123,46,19,Color("63819b"))
		for x in [298,327]:
			draw_circle(Vector2(x,145),9,INK)
			draw_circle(Vector2(x,145),4,GOLD)
	if not decision: pilot(Vector2(172,154))

func window_scene():
	box(0,0,480,270,Color("152232"))
	for i in 9:
		var x=i*60
		box(x-20,43,40,112,Color("294155"))
		box(x-16,48,31,99,Color("265968"))
		box(x-15,51,3,92,Color("579da5"))
		box(x-18,42,36,4,MINT)
		for j in 10: draw_circle(Vector2(x+12*sin(j),145-fposmod(j*9+age*5,89)),1,Color(MINT,0.44))
	robot(Vector2(251,112+sin(age)),1.26)
	box(0,0,480,180,Color("2ed4d41c"))
	for i in 5:
		box(8+i*99,0,6,180,Color("10172c"))
		poly([14+i*99,0,43+i*99,0,-25+i*99,152,-54+i*99,152],Color("ffffff0c"))
	box(0,158,480,50,INK)
	for i in 12: box(10+i*40,164,29,2,Color("418494"))
	if scene_id=="A4-07" and beat>=1:
		draw_set_transform(Vector2(168,153-17*smoothstep(0,1,age)),0.13,Vector2.ONE)
		box(-16,-23,31,73,INK)
		for i in 4: box(-16+8*i,-43-4*sin(i),6,25,INK)
		box(11,-15,13,9,INK)
		draw_set_transform(Vector2.ZERO)
