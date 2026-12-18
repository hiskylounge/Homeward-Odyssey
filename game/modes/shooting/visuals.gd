extends RefCounted

static func missile(canvas,tail,h,length_px):
	var core=Color("dfffff")
	var r=h*0.5
	var a=tail+Vector2(r,0)
	var b=tail+Vector2(length_px-r,0)
	for scale in [3.5,2.0]:
		canvas.draw_circle((a+b)*0.5,h*scale*0.72,Color(0.22,0.86,1,0.09),true,-1,true)
	canvas.draw_colored_polygon([tail+Vector2(2,-r*0.72),tail-Vector2(h*2,0),tail+Vector2(2,r*0.72)],Color("49d8f4"))
	canvas.draw_line(a,b,core,h,true)
	canvas.draw_circle(a,r,core,true,-1,true)
	canvas.draw_circle(b,r,core,true,-1,true)

static func fire_layer(canvas,model):
	var combat=model.combat
	for shot in combat.active:
		var x=shot.x+(model.t-shot.start)*combat.speed
		missile(canvas,Vector2(x,shot.y),combat.height,combat.length_px)

static func sparks(canvas,model):
	for i in range(model.combat.effects.size()-1,-1,-1):
		var hit=model.combat.effects[i]
		var u=(model.t-hit[0])/0.20
		if u>=1: break
		var color=Color(1,0.58,0.29,0.6*(1-u))
		var pos=hit[1]-Vector2(model.vx*0.2*u,0)
		canvas.draw_circle(pos,34*(1-u),color)
		for k in 9:
			var ray=Vector2.from_angle(k*TAU/9+0.5)
			var point=pos+ray*(17+u*(55+13*(k%3)))
			canvas.draw_colored_polygon([point+ray*10,point+ray.orthogonal()*4,point-ray.orthogonal()*4],color)

static func rock(canvas,tex,box,source,part):
	var tint=Color("fa9074") if part.red else Color("9ecbff")
	canvas.draw_texture_rect_region(tex,box,source,tint)
	if not part.red: return
	var edge=PackedVector2Array()
	for p in part.poly:
		edge.append(box.position+(p-part.box.position)/part.box.size*box.size)
	edge.append(edge[0])
	canvas.draw_polyline(edge,Color("ffac8c"),1.7,true)
	var center=box.get_center()
	var scale=box.size
	var flip=-1 if int(part.id.substr(1))%2 else 1
	for vein in [
		[Vector2(-0.18,-0.38),Vector2(0.055,-0.17),Vector2(-0.09,0.01),Vector2(0.08,0.09),Vector2(-0.04,0.39)],
		[Vector2(-0.09,0.01),Vector2(-0.25,-0.04),Vector2(-0.38,0.065)],
		[Vector2(0.08,0.09),Vector2(0.31,-0.12),Vector2(0.36,-0.09)]]:
		var line=PackedVector2Array()
		for p in vein: line.append(center+p*scale*Vector2(flip,1))
		canvas.draw_polyline(line,Color("ff342659"),scale.y*0.088,true)
		canvas.draw_polyline(line,Color("ff482e"),scale.y*0.044,true)
		canvas.draw_polyline(line,Color("ffcf90"),scale.y*0.014,true)

# A round armored body keeps the hit silhouette independent of aim.
static func hunter(canvas,center,radius,angle,charge,clock,dashing=false):
	var size=radius*(1.0-0.15*charge)/64.0
	canvas.draw_set_transform(center,angle,Vector2.ONE*size)
	var ink=Color("190f29")
	var hot=Color("ff3a34")
	var bone=Color("fff0bc")
	var shine=Color("ffb15d").lerp(hot,charge)
	var plate=Color("983451").lerp(hot,charge*0.9)
	var dark=Color("501c43").lerp(Color("c32735"),charge)
	var v=Vector2.ZERO
	if charge>0:
		for i in 6:
			canvas.draw_circle(v,67+i*5,Color(1,0.05,0.04,charge*0.09))
	if dashing:
		for i in 3:
			canvas.draw_colored_polygon([Vector2(28,-35+25*i),Vector2(150-i*15,-25+25*i),Vector2(28,-15+25*i)],Color("ff563957"))
	canvas.draw_circle(v,64,ink,true,-1,true)
	canvas.draw_circle(v,61,dark,true,-1,true)
	canvas.draw_arc(v,62,0,TAU,72,shine,3,true)
	var bite=4*sin(clock*7) if not dashing else 10.0
	for side in [-1,1]:
		canvas.draw_set_transform(center,angle,Vector2(size,size*side))
		canvas.draw_colored_polygon([Vector2(-52,18),Vector2(-34,45),Vector2(-5,60),Vector2(28,52),Vector2(50,32),Vector2(58,12),Vector2(26,24),Vector2(-6,6)],plate)
		canvas.draw_colored_polygon([Vector2(-39,42),Vector2(-15,56),Vector2(14,54),Vector2(-8,45)],shine)
		for i in 3:
			var p=Vector2(15+i*13,26-i*4)
			canvas.draw_colored_polygon([p,p+Vector2(8,-3),p+Vector2(14,13-i*3)],ink)
		canvas.draw_colored_polygon([Vector2(-60,7),Vector2(-45,33),Vector2(-9,23),Vector2(0,0),Vector2(-19,0)],ink)
		for i in 3:
			var p=Vector2(-55+14*i,13+i*4)
			canvas.draw_colored_polygon([p,p+Vector2(12,3),p+Vector2(2,15+bite*.5)],bone)
		canvas.draw_colored_polygon([Vector2(-59,12+bite*.35),Vector2(-39,37),Vector2(-14,32),Vector2(-35,30)],shine)
		canvas.draw_colored_polygon([Vector2(-23,8),Vector2(1,34),Vector2(39,17),Vector2(45,0),Vector2(-20,0)],dark)
	canvas.draw_set_transform(center,angle,Vector2.ONE*size)
	canvas.draw_circle(Vector2(9,0),25,ink,true,-1,true)
	canvas.draw_circle(Vector2(7,0),19,shine,true,-1,true)
	canvas.draw_circle(Vector2(3,0),14,bone,true,-1,true)
	canvas.draw_line(Vector2(-1,-10),Vector2(-1,10),ink,7,true)
	canvas.draw_circle(Vector2(-5,-6),3,Color.WHITE)
	if charge>0: canvas.draw_circle(v,63,Color(1,0.04,0.03,charge*0.36))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_hunt(canvas,m,debug,unit=null):
	var h=m.hunt if unit==null else unit
	for i in range(h.impacts.size()-1,-1,-1):
		var impact=h.impacts[i]
		var u=(m.t-impact[0])/0.2
		if u>=1: break
		var col=Color(1,0.52,0.22,0.6*(1-u))
		canvas.draw_circle(impact[1],48*(1-u),col)
		for k in 12:
			var ray=Vector2.from_angle(k*TAU/12)
			var p=impact[1]+ray*(12+u*(55+12*(k%4)))
			canvas.draw_line(p,p+ray*15,col,7*(1-u),true)
	if h.phase=="" or (m.machine and h.kind!=3): return
	var p=h.pos(m.t)
	var charge=0.0
	var angle=0.0
	if h.phase=="charge":
		charge=clampf((m.t-h.since)/h.WINDUP,0,1)
		angle=(p-h.locked).angle()*smoothstep(0,0.78,charge)
	elif h.phase=="dash": angle=(-h.velocity).angle()
	hunter(canvas,p,h.R,angle,charge,m.t,h.phase=="dash")
	if debug:
		canvas.draw_arc(p,h.R,0,TAU,72,Color.ORANGE,2,true)
		canvas.draw_string(canvas.heavy,p+Vector2(-29,-74),h.id,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color.WHITE)

static func turret(canvas,p,r,heat,burst):
	canvas.draw_set_transform(p,0,Vector2.ONE*r/64.0)
	var ink=Color("10172a")
	var edge=Color("838fa8")
	var copper=Color("e87932")
	var zero=Vector2.ZERO
	canvas.draw_circle(zero,64,ink,true,-1,true)
	canvas.draw_arc(zero,62,0,TAU,96,edge,3,true)
	for side in [-1,1]:
		canvas.draw_set_transform(p,0,Vector2(1,side)*r/64.0)
		canvas.draw_colored_polygon([Vector2(-55,18),Vector2(-39,44),Vector2(-12,59),Vector2(16,58),Vector2(46,38),Vector2(59,13),Vector2(30,13),Vector2(-14,24)],Color("a5b1c6") if side<0 else Color("52637f"))
		canvas.draw_colored_polygon([Vector2(-36,44),Vector2(-12,59),Vector2(16,58),Vector2(31,47),Vector2(-10,51)],Color("d9e0ec") if side<0 else Color("34455f"))
		canvas.draw_colored_polygon([Vector2(12,45),Vector2(34,23),Vector2(55,18),Vector2(44,36)],copper)
		canvas.draw_line(Vector2(-48,22),Vector2(-34,37),ink,6,true)
		for i in 3: canvas.draw_line(Vector2(-21+i*9,33),Vector2(-15+i*9,42),ink,4,true)
	canvas.draw_set_transform(p,0,Vector2.ONE*r/64.0)
	canvas.draw_line(Vector2(50,-9),Vector2(50,9),Color("ff9048"),5,true)
	canvas.draw_rect(Rect2(-61,-13,61,26),Color("495971"))
	canvas.draw_rect(Rect2(-61,-9,58,6),edge)
	canvas.draw_rect(Rect2(-52,-14,7,28),ink)
	canvas.draw_circle(Vector2(7,0),30,ink,true,-1,true)
	canvas.draw_circle(Vector2(7,0),25,Color("445571"),true,-1,true)
	canvas.draw_arc(Vector2(7,0),23,-2.5,1.4,44,edge,3,true)
	canvas.draw_circle(Vector2(7,0),18,ink,true,-1,true)
	canvas.draw_circle(Vector2(7,0),12,copper,true,-1,true)
	canvas.draw_circle(Vector2(4,-2),7,Color("ffdf95"),true,-1,true)
	var port=Vector2(-64,0)
	canvas.draw_line(port+Vector2(2,-10),port+Vector2(2,10),Color("ff852c"),4,true)
	if heat>0 or burst>0:
		for i in 5:
			canvas.draw_circle(port,(15+i*4)*heat+burst*22,Color(1,0.35,0.04,(heat+burst)*0.13))
		canvas.draw_circle(port,12*heat+burst*17,Color("ff8424").lerp(Color("ffffca"),maxf(heat,burst)),true,-1,true)
		if burst>0: canvas.draw_line(port,port-Vector2(51*burst,0),Color(1,0.9,0.5,burst),5,true)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_machine(canvas,m,debug,unit=null):
	if unit!=null and unit.kind==3: return
	var h=m.hunt if unit==null else unit
	if h.phase!="":
		var p=h.pos(m.t)
		var heat=clampf(1-(h.until-m.t)/h.WINDUP,0,1) if h.charging() else 0.0
		if h.kind==0: turret(canvas,p,h.R,heat,maxf(0,1-(m.t-h.flash)/0.09))
		else: drone(canvas,p,h.R,h.kind)
		if debug:
			canvas.draw_arc(p,h.R,0,TAU,72,Color.ORANGE,2,true)
			canvas.draw_string(canvas.heavy,p+Vector2(-30,-74),h.id,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color.WHITE)
	for b in h.missiles:
		var tail=h.tail(b,m.t)
		var r=h.SHOT_H/2
		var a=tail-Vector2(r,0)
		var end=tail-Vector2(h.SHOT_W-r,0)
		canvas.draw_colored_polygon([tail-Vector2(3,r),tail+Vector2(24,0),tail+Vector2(-3,r)],Color("ff6d29be"))
		for i in [1.9,1.0,0.45]:
			var tint=Color("ff892b41") if i>1 else (Color("ff6e1c") if i==1 else Color("fff39d"))
			canvas.draw_line(a,end,tint,h.SHOT_H*i,true)
			canvas.draw_circle(a,r*i,tint,true,-1,true)
			canvas.draw_circle(end,r*i,tint,true,-1,true)
		if b.id in m.hit_ids or debug:
			canvas.draw_arc((a+end)*0.5,34,0,TAU,46,Color("fff3a4"),3,true)
			canvas.draw_string(canvas.heavy,end-Vector2(0,44),b.id,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color.WHITE)

static func drone(canvas,p,r,kind):
	canvas.draw_set_transform(p,0,Vector2.ONE*r/64.0)
	var ink=Color("10192c")
	var light=Color("59d9ff") if kind==1 else Color("ec88ff")
	for pair in [[64,ink],[60,Color("839ab5")],[55,Color("374966")],[46,ink],[39,light.darkened(0.78)]]:
		canvas.draw_circle(Vector2.ZERO,pair[0],pair[1],true,-1,true)
	for side in [-1,1]:
		var a=side*PI/2
		canvas.draw_arc(Vector2.ZERO,54,a-0.59,a+0.59,30,light,7,true)
		canvas.draw_arc(Vector2.ZERO,59,a-0.36,a+0.36,20,Color.WHITE,2,true)
	if kind==1:
		for x in [-22,3]:
			canvas.draw_polyline([Vector2(x+18,-25),Vector2(x-5,0),Vector2(x+18,25)],light,9,true)
	else:
		canvas.draw_arc(Vector2.ZERO,24,0,TAU,48,light,4,true)
		for i in 4:
			var axis=Vector2.RIGHT.rotated(i*PI/2)
			canvas.draw_line(axis*17,axis*36,light,5,true)
		canvas.draw_circle(Vector2.ZERO,11,light)
		canvas.draw_circle(Vector2(-3,-3),5,Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO)
