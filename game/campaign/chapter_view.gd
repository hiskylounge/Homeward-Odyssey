extends Control
# Temporary wide panels. The story owns the view keys and all progression.
const DARK=Color("100f23")
const STEEL=Color("343650")
const RIM=Color("646587")
const LAMP=Color("91f6ec")
const GOLD=Color("ffbf86")

var scene_id
var age=0.0
var rng=RandomNumberGenerator.new()

func _init(view):
	scene_id=view
	size=Vector2(480,116)
	scale=Vector2(4,4)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	set_process(view in ["ring","lights","meeting","signal"])

func _process(delta):
	age+=delta
	queue_redraw()
	if age>4.0: set_process(false)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func light(x,y,r,c=LAMP):
	draw_circle(Vector2(x,y),r*3,Color(c,0.09))
	draw_circle(Vector2(x,y),r*1.6,Color(c,0.21))
	draw_circle(Vector2(x,y),r,c)

func sky(a,b):
	for y in 58:
		box(0,y*2,480,2,a.lerp(b,float(y)/57))
	for i in 140:
		box(rng.randi_range(0,480),rng.randi_range(0,100),1,1,Color("bbb6dc"))

func frame():
	for i in [0,1]:
		var x=480*i
		var d=1-2*i
		draw_line(Vector2(x+105*d,-6),Vector2(x+48*d,122),DARK,12)
		draw_line(Vector2(x+112*d,-6),Vector2(x+55*d,122),RIM,2)
	box(0,106,480,10,DARK)
	box(142,101,196,7,STEEL)
	for x in range(155,325,9): box(x,104,5,1,GOLD if x%2 else LAMP)

func surface():
	sky(Color("302344"),Color("e7a079"))
	draw_circle(Vector2(156,67),29,Color("ffcc98"))
	for x in range(0,480,3):
		var h=27+int(6*sin(x*0.041)+4*cos(x*0.066))
		box(x,116-h,3,h,Color("775073"))
	if scene_id=="wreck":
		draw_line(Vector2(242,100),Vector2(314,19),DARK,39)
		draw_line(Vector2(228,86),Vector2(300,6),RIM,3)
		for i in 6: box(244+i*10,82-i*11,10,3,STEEL)
		box(319,37,2,42,DARK)
	else:
		for i in 29:
			var x=rng.randi_range(190,373)
			var h=rng.randi_range(12,56)
			box(x,94-h,11,h,STEEL)
			box(x,94-h,2,h,RIM)
		if scene_id=="ruins":
			for x in [42,92,350,415]:
				box(x,8+x%36,34,100,DARK)
			box(226,68,26,28,DARK)
			box(237,22,2,51,STEEL)
			light(238,22,2,GOLD)
	for x in range(0,480,4):
		var h=19+int(6*sin(x*0.03))
		box(x,116-h,4,h,Color("342440"))

func hall():
	box(0,0,480,116,DARK)
	for i in 7:
		var inset=i*8
		var x=38+i*28
		draw_rect(Rect2(x,inset,480-2*x,116-2*inset),STEEL,false,4)
		for side in [x,480-x]:
			box(side-3,inset+4,6,108-2*inset,RIM)
			if scene_id=="lights" and age>i*0.32:
				light(side,58,3)
			elif scene_id!="lights":
				box(side-1,52,2,12,GOLD)
	if scene_id in ["hall","refuel"]:
		for x in range(0,480,48):
			box(x,0,32,24+x%41,DARK)
			box(x,0,2,22+x%41,RIM)
		box(204,34,72,68,DARK)
		box(208,38,64,60,STEEL)
		for k in 5: box(216+k*10,54,7,27,LAMP if scene_id=="refuel" else RIM)

func encounter():
	box(0,0,480,116,DARK)
	if scene_id=="ring":
		for i in 12:
			if i<11 and age>(i+1)*0.19: continue
			var a=i*TAU/12
			var radius=clampf((age-2.1)/1.5,0,1)
			light(240+cos(a)*90*(1-radius),58+sin(a)*39,2+10*radius)
	elif age<1.25:
		box(0,91,480,25,STEEL)
		box(182,71,70,20,RIM)
		box(195,61,31,12,STEEL)
		var y=minf(0,age*105-54)
		box(282,y,26,86,RIM)
		box(259,y+79,56,21,Color("676683"))
		box(259,y+97,56,5,DARK)
	else:
		hall()
		box(185,77,110,35,DARK)
		box(206,20,68,60,RIM)
		box(210,23,60,54,STEEL)
		box(202,34,76,28,DARK)
		light(240,48,8)
		frame()

func _draw():
	rng.seed=181
	match scene_id:
		"city","wreck","ruins": surface()
		"hall","passage","lights","refuel": hall()
		"ring","meeting": encounter()
		_:
			sky(Color("121329"),Color("473968") if scene_id!="voice" else Color("773f66"))
			if scene_id in ["orbit","signal"]:
				draw_circle(Vector2(291,89),65,Color("b392b4"))
				draw_circle(Vector2(303,98),68,Color("504874"))
				if scene_id=="signal":
					for i in 3:
						draw_arc(Vector2(247,52),10+i*9+fmod(age*10,9),PI,TAU,24,LAMP,1)
				else:
					for i in 20:
						var x=rng.randi_range(70,219)
						var y=rng.randi_range(0,99)
						box(x,y,rng.randi_range(2,12),5,STEEL)
			if scene_id=="watch":
				for x in [207,274]:
					draw_circle(Vector2(x,57),34,GOLD)
					draw_circle(Vector2(x,57),31,STEEL)
				draw_circle(Vector2(207,57),28,Color("7797ad"))
				for x in [194,207,220]:
					var y=55 if x==207 else 43
					box(x-4,y,8,8,DARK)
					box(x-5,y+9,10,61-y+8,Color("efd3ba"))
				draw_line(Vector2(274,57),Vector2(260,40),GOLD,2)
				draw_line(Vector2(274,57),Vector2(290,50),GOLD,2)
			if scene_id in ["reflection","voice"]:
				for i in 16: box(110+i*17,38+i*31%52,6+i%7,3,STEEL)
				if scene_id=="reflection":
					draw_circle(Vector2(240,52),19,Color("ffffff1a"))
					box(212,74,56,32,Color("ffffff1a"))
			frame()
	box(0,115,480,1,Color("737099"))
