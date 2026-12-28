extends RefCounted
# The two heights refer to the tips of the spikes, not the chain anchor.
const KINDS=["drop","cycle"]
const INK=Color("192339")
const STEEL=Color("8998ad")
const ORANGE=Color("ff8b30")
const LIGHT=Color("ffd16e")
const HOT=Color("ff424e")
var spec
var elapsed=-1.0
var tip
var gone=false
var warning=false

static func body_height(z):
	return clampf((z.b-z.a)*.62,48,190)

func _init(row):
	spec=row
	tip=row.top

func update(x,previous,dt):
	if gone: return
	var z=spec
	if elapsed<0:
		var trigger=(z.a+z.b)*.5-z.lead
		if maxf(previous,x)<trigger: return
		elapsed=0.0
		if previous<trigger: dt*=(x-trigger)/(x-previous)
	elapsed+=dt
	var travel=(z.top-z.bottom)/float(z.speed)
	var phase=elapsed
	if z.kind=="cycle": phase=fposmod(phase,z.delay+2*travel+.25)
	warning=phase<z.delay
	var t=phase-z.delay
	if t<=0: tip=z.top
	elif t<travel: tip=z.top-t*z.speed
	elif z.kind=="drop":
		tip=z.bottom
		gone=true
	elif t<travel+.25: tip=z.bottom
	else: tip=minf(z.top,z.bottom+(t-travel-.25)*z.speed)

func advance(m,previous,dt,radius):
	if gone: return
	var old=tip
	update(m.x,previous,dt)
	var z=spec
	var w=z.b-z.a
	var h=body_height(z)
	var left=(m.x-radius-z.a)/w
	var right=(m.x+radius-z.a)/w
	var high=(m.y+m.course.avatar_height-minf(old,tip))/h
	var low=(m.y-maxf(old,tip))/h
	if right<0 or left>1 or high<0 or low>1: return
	# Bevel the upper housing and leave gaps between the four teeth.
	if high>=.32:
		var inset=clampf((low-.62)*.62,0,.24)
		if left<=1-inset and right>=inset:
			m.fail="DROP_TRAP"
			return
	if low>.32: return
	for i in 4:
		var center=.14+i*.24
		var half=.11*minf(1,high/.32)
		if left<=center+half and right>=center-half: m.fail="DROP_TRAP"

func paint(view,m):
	if gone: return
	var z=spec
	var p=view.world((z.a+z.b)*.5,tip)
	var w=(z.b-z.a)/m.zoom_out
	var h=body_height(z)/m.zoom_out
	var anchor=view.world((z.a+z.b)*.5,z.top+body_height(z)).y-28
	if p.x+w*.5<0 or p.x-w*.5>1920 or p.y<0 or anchor>1080: return
	var y0=p.y-h
	var c=p.x
	var step=16/m.zoom_out
	var y=anchor+maxf(0,floorf((-anchor-15)/step))*step
	while y<minf(y0,1090):
		var link=Rect2(c-6,y,12,step+5)
		view.draw_rect(link.grow(2),INK,false,4)
		view.draw_rect(link,STEEL,false,2)
		y+=step
	view.draw_circle(Vector2(c,anchor),10,INK)
	view.draw_circle(Vector2(c,anchor),6,STEEL)
	var rim=HOT if warning else Color("ca4932")
	for i in 4:
		var x=c+(-.36+.24*i)*w
		var triangle=PackedVector2Array([Vector2(x-.11*w,p.y-.32*h),Vector2(x,p.y),Vector2(x+.11*w,p.y-.32*h)])
		view.draw_colored_polygon(triangle,LIGHT)
		triangle.append(triangle[0])
		view.draw_polyline(triangle,INK,3,true)
	var cover=PackedVector2Array()
	for v in [Vector2(-.5,.32),Vector2(-.5,.62),Vector2(-.26,1),Vector2(.26,1),Vector2(.5,.62),Vector2(.5,.32)]:
		cover.append(p+Vector2(v.x*w,-v.y*h))
	view.draw_colored_polygon(cover,ORANGE)
	cover.append(cover[0])
	view.draw_polyline(cover,INK,4,true)
	view.draw_rect(Rect2(c-.5*w+2,p.y-h*.46,w-4,h*.13),rim)
	view.draw_rect(Rect2(c-w*.24,y0+h*.18,w*.48,h*.23),INK)
	view.draw_rect(Rect2(c-w*.19,y0+h*.24,w*.38,h*.10),HOT if warning else LIGHT)
	if warning:
		var floor_y=view.world((z.a+z.b)*.5,z.bottom).y
		view.draw_dashed_line(p,Vector2(c,floor_y),HOT,3,12)
		view.draw_line(Vector2(c-w*.5,floor_y),Vector2(c+w*.5,floor_y),HOT,5)
