extends RefCounted
const TYPES:={"normal":"일반","path":"경로 방해","target":"타겟"}
const GOLD:=Color("ffb340")
const PINK:=Color("ff357c")

static func paint(c,m,debug:bool):
	var system=m.skyfall
	for b in system.active:
		var time:float=m.now-b.at
		var pos:Vector2=c.world(b.x+time*b.vx,b.y+time*b.vy)
		var radius:float=b.r/m.zoom_out
		var target:bool=b.kind=="target"
		var color:=PINK if target else GOLD
		var back:=-Vector2(b.vx,-b.vy).normalized()
		var side:=back.orthogonal()
		if debug:
			var t:float=b.stop-b.at
			var end:Vector2=c.world(b.x+t*b.vx,b.y+t*b.vy)
			c.draw_dashed_line(pos,end,Color(color,.8),2.5,13)
			c.draw_arc(end,12,0,TAU,24,color,2,true)
			c.caption(clampf(pos.x+44,24,1640),clampf(pos.y+30,140,945),b.id+"  "+TYPES[b.kind],21)
		# Decorative tail and sparks have no collision shapes.
		for i in range(12,0,-1):
			c.draw_circle(pos+back*radius*i*.44,radius*(1.25-i*.078),Color(color,.15),true,-1,true)
		for i in 7:
			var f:=fposmod(time*2.5+i*.31,1.0)
			var a:=pos+back*radius*(1+f*6)+side*radius*sin(i*53.7)*(1.0+f*.7)
			c.draw_line(a,a+back*radius*.5,Color(color,1-f),3,true)
		for i in 3:
			var offset:float=(i-1)*.46
			var p:=pos+side*radius*offset
			var length:float=radius*(4+cos(i*4+time*23)*.7-absf(offset)*3)
			c.draw_colored_polygon(PackedVector2Array([p-side*radius*.45,p+side*radius*.45,p+back*length]),Color(color,.85))
		c.draw_circle(pos,radius*1.55,Color(color,.16),true,-1,true)
		c.draw_circle(pos,radius,Color("fff6cc"),true,-1,true)
		c.draw_circle(pos,radius*.87,color,true,-1,true)
		c.draw_circle(pos-back*radius*.12,radius*.65,Color("571737" if target else "863521"),true,-1,true)
		c.draw_arc(pos,radius*.7,back.angle()+1.6,back.angle()+3.55,16,Color.WHITE,3,true)
		if target:
			for k in 4:
				var d:=Vector2.RIGHT.rotated(PI*.5*k+PI*.25)
				c.draw_line(pos+d*radius*1.16,pos+d*radius*1.72,PINK,5,true)
			c.draw_polyline(PackedVector2Array([pos-side*radius*.46,pos-back*radius*.45,pos+side*radius*.46]),Color.WHITE,4,true)
		if debug: c.draw_arc(pos,radius,0,TAU,32,Color.CYAN,2,true)
	for b in system.bursts:
		var f:=clampf((m.now-b.stop)/system.cfg.explosion_seconds,0,1)
		var life:float=b.stop-b.at
		var p:Vector2=c.world(b.x+b.vx*life,b.y+b.vy*life)
		var color:=PINK if b.kind=="target" else GOLD
		var r:float=b.r/m.zoom_out
		c.draw_circle(p,r*(1-f),Color.WHITE)
		c.draw_arc(p,r*(1+2*f),0,TAU,32,Color(color,1-f),5,true)
		for i in 11:
			var a:=Vector2.RIGHT.rotated(i*TAU/11)*r*(2+sin(i*17)*.7)
			c.draw_line(p+a*f,p+a*(f+.4),Color(color,1-f),4,true)
	if debug:
		c.draw_rect(Rect2(1350,76,532,133),Color("101c34df"))
		c.caption(1375,113,"SEED  %d    ·    생성 검사 최대 %.2f ms"%[system.seed_value,system.peak_us*.001],21)
		c.caption(1375,149,"활성 %d    예약 %d    검사 %d"%[system.active.size(),system.pending.size(),system.checks],22,c.TEAL)
		c.caption(1375,185,"F8  궤적 지도     F9  실패 분포",22)

static func freeze(c,m,age:float):
	var ok:bool=m.clock.result.success
	var p:Vector2=c.runner.position+Vector2.UP*68/m.zoom_out
	if m.fail=="METEOR":
		var b:Dictionary=m.skyfall.victim
		p=c.world(b.x+b.vx*(m.now-b.at),b.y+b.vy*(m.now-b.at))
	elif m.fail=="OBSTACLE":
		var hit:Dictionary=m.obstacles.contact.points.front()
		p=c.world(hit.x,hit.y)
	p.y=clampf(p.y,50,1030)
	var color:Color=c.TEAL if ok else Color("ff664a")
	c.draw_rect(Rect2(0,0,1920,1080),Color(color,.18*exp(-age*9)))
	c.draw_arc(p,38+age*85,0,TAU,60,Color(color,.92),5,true)
	c.center(290,("탐험 완료" if ok else {"METEOR":"별똥별 피격","OBSTACLE":"장애물 충돌","PUSH_OUT":"단차에 밀려 화면 이탈","CLIFF_FALL":"추락"}.get(m.fail,m.fail)),45,Color.WHITE)
