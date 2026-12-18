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

static func draw_hunt(canvas,m,debug):
	var h=m.hunt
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
	if h.phase=="": return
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
