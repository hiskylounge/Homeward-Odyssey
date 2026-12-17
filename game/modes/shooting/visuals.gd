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
