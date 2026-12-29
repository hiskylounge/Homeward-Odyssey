extends "res://campaign/vista.gd"
# Navigation and takeoff share one background, one ship and one curve per route.
const SKY=preload("res://assets/campaign/orbit.png")
const SCOUT=preload("res://assets/campaign/scout.png")
const HOME=Vector2(198,135)
const PIN=Vector2(77,121)
const AMBER=Color("ffca77")
static var waypoint
var routes=[]
var buttons=[]
var survey
var pager
var hint
var selected=0
var survey_hint=""
var capacity=5
var fuel=0
var pitch=0.0
var guidance=""

class Action extends Button:
	var chart
	var slot
	var detail
	# The visible object, path and caption are one control with a single focus stop.
	func _has_point(point):
		if Rect2(Vector2.ZERO,size).has_point(point): return true
		var p=(position+point)/4.0
		if slot<0: return p.y>40 and p.y<236 and p.distance_to(Vector2(36,137))<132
		if p.distance_to(chart.target(slot))<29: return true
		if p.x<236: return false
		for n in range(1,17):
			var a=chart.course(slot,(n-1)/16.0)
			var b=chart.course(slot,n/16.0)
			if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p)<6: return true
		return false

func make_globe():
	# Every unidentified destination uses the same marker regardless of route or event.
	if kind=="launch" or DisplayServer.get_name()=="headless": return null
	if not waypoint: waypoint=globe_texture(0,Color("6fbcf4"))
	return waypoint

func target(slot):
	return Vector2(315,135 if routes.size()==1 else 78 if slot==0 else 192)

func course(slot,t):
	var end=target(slot)
	return HOME.bezier_interpolate(HOME+Vector2(48,0),end-Vector2(52,0),end,t)

func set_course(route,total):
	selected=route%2
	routes.resize(mini(2,total-route+selected))

func caption(parent,typeface,value,at,extent,points,tint=ICE):
	var line=Label.new()
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("font",typeface)
	line.add_theme_font_size_override("font_size",points)
	line.add_theme_color_override("font_color",tint)
	line.add_theme_color_override("font_shadow_color",Color("040b1be0"))
	line.add_theme_constant_override("shadow_offset_y",2)
	line.position=at
	line.size=extent
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.text=value
	parent.add_child(line)
	return line

func panel(color,edge):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=edge
	style.set_border_width_all(2)
	style.border_width_left=6
	style.set_corner_radius_all(8)
	style.content_margin_left=32
	style.content_margin_bottom=48
	return style

func action_button(ui,slot,at,title,subtitle,blocked,callback):
	var b=Action.new()
	b.chart=self
	b.slot=slot
	b.position=at
	b.size=Vector2(430,134)
	b.text=title
	b.disabled=blocked
	if blocked: b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_FORBIDDEN if blocked else Control.CURSOR_POINTING_HAND
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font",ui.font)
	b.add_theme_font_size_override("font_size",36)
	var tone=AMBER if slot<0 else MINT
	var active=Color("392615f7") if slot<0 else Color("0b333ff7")
	b.add_theme_stylebox_override("normal",panel(Color("071327ed"),Color(tone,0.58)))
	for k in ["hover","pressed","hover_pressed"]:
		b.add_theme_stylebox_override(k,panel(active,tone))
	b.add_theme_stylebox_override("focus",panel(active,tone))
	b.add_theme_stylebox_override("disabled",panel(Color("15192cec"),Color("925766")))
	for k in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(k,Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("dfd2d9"))
	b.detail=caption(b,ui.font,subtitle,Vector2(32,71),Vector2(385,48),27,Color("ffa08b") if blocked else tone)
	ui.page.add_child(b)
	b.pressed.connect(ui.invoke.bind(ui.page.get_instance_id(),callback))
	if not blocked:
		b.focus_entered.connect(aim.bind(slot))
		b.mouse_entered.connect(b.grab_focus)
		if not ui.first:
			ui.first=b
			b.grab_focus()
	return b

func aim(slot):
	selected=slot
	if is_instance_valid(hint):
		hint.text=guidance if slot>=0 else survey_hint
	queue_redraw()

func render(ui,note,offset):
	var trip=ui.trip
	var s=trip.state
	var r=s.run
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var opts=trip.options()
	var end=mini(offset+2,opts.size())
	ui.screen("","","")
	ui.stack.hide()
	ui.page.add_child(self)
	ui.page.move_child(self,0)
	fuel=int(s.fuel)
	capacity=int(trip.arc.cfg.capacity)
	var chapter=["","","2막   만남","3막   의문과 불안","4막   진실과 갈등"][int(r.act)]
	var title=chapter+"     /     항해  %d / %d"%[r.step+1,trip.arc.steps(r)]
	caption(ui.page,ui.font,title,Vector2(72,32),Vector2(1000,55),33,MINT)
	var leg=trip.arc.cfg.legs[s.node]
	var line=leg.beats[r.step] if leg.has("beats") else leg.group
	caption(ui.page,ui.font,line,Vector2(72,94),Vector2(1350,50),29)
	caption(ui.page,ui.font,"연료",Vector2(1170,30),Vector2(105,60),31,AMBER)
	caption(ui.page,ui.font,"%d / %d"%[fuel,capacity],Vector2(1512,30),Vector2(140,60),33)
	ui.menu_key()
	for i in range(offset,end): routes.append(opts[i].blocked)
	for i in range(offset,end):
		var opt=opts[i]
		var detail="필요 연료 미확인" if fuel else "연료가 없습니다"
		if opt.has("cost"):
			var left=fuel-opt.cost
			detail="연료 %d 사용   →   %d 남음"%[opt.cost,left] if left>=0 else "연료 %d 필요   ·   %d 부족"%[opt.cost,-left]
		var pos=target(i-offset)*4+Vector2(120,-67)
		var b=action_button(ui,i-offset,pos,"다음 행성으로 출발",detail,opt.blocked,ui.choose.bind(i))
		buttons.append(b)
	if trip.can_explore():
		var res=trip.voyage.policy.exploration.resources[resource]
		var reward_limit=int(res.rewards[-1])
		var room=mini(capacity-fuel,reward_limit)
		var detail="연료 최대 +%d   ·   한 번만 가능"%room if room else "연료가 가득 찼습니다"
		survey_hint="자원 %s    ·    완주 시 연료 %d칸"%[res.name,reward_limit]
		if not room: survey_hint="연료가 가득 차서 탐험해도 더 채울 수 없습니다."
		elif room<reward_limit: survey_hint+=" 중 %d칸 충전"%room
		survey_hint+="    ·    Space로 두 번까지 점프"
		survey=action_button(ui,-1,Vector2(93,566),"이 행성 탐험하기",detail,false,ui.choose.bind(-1))
		guidance="출발하면 이 행성을 탐험할 수 없습니다."
		if opts.all(func(o): return o.blocked): survey_hint="탐험해서 연료를 채우세요.    ·    Space로 두 번까지 점프"
	else:
		var place="출발 지점" if not r.jumps or not r.step else "탐험 완료"
		caption(ui.page,ui.font,place,Vector2(72,796),Vector2(480,60),34,AMBER)
		guidance="다음 행성을 선택하세요." if s.flags.compass else "나침반이 없어 필요한 연료를 알 수 없습니다."
	if opts.size()>2:
		pager=Button.new()
		pager.text="다른 항로 보기   %d / %d"%[floori(offset/2.0)+1,ceili(opts.size()/2.0)]
		pager.position=Vector2(1410,507 if routes.size()==2 else 730)
		pager.size=Vector2(360,66)
		pager.add_theme_font_override("font",ui.font)
		pager.add_theme_font_size_override("font_size",26)
		ui.page.add_child(pager)
		pager.pressed.connect(ui.invoke.bind(ui.page.get_instance_id(),ui.show_scene.bind("",end%opts.size())))
		if not ui.first:
			ui.first=pager
			pager.grab_focus()
	var message=note if note else s.message if not ui.acknowledged else ""
	if message:
		var feedback=caption(ui.page,ui.font,message,Vector2(72,888),Vector2(1776,90),26,AMBER)
		feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint=caption(ui.page,ui.font,"",Vector2(72,985),Vector2(1350,60),28)
	caption(ui.page,ui.font,"방향키   선택       Enter   결정",Vector2(1370,985),Vector2(440,60),25,Color("bed1ea")).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	aim(selected)

func draw_route(slot):
	var end=target(slot)
	var lit=selected==slot
	var tone=Color("eb8a81") if routes[slot] else MINT if lit else Color("b6c7ee")
	var points=PackedVector2Array()
	for i in 33: points.append(course(slot,i/32.0))
	draw_polyline(points,Color(INK,0.6),2.5,true)
	draw_polyline(points,Color(tone,0.7 if lit else 0.45),0.75,true)
	for i in 12:
		var t=fposmod(i/12.0+(age*0.13 if lit else 0.0),1)
		var p=course(slot,t)
		if p.distance_to(end)<26: continue
		draw_circle(p,1.05 if lit else 0.8,tone)
	var mid=course(slot,0.54)
	draw_set_transform(mid,mid.angle_to_point(course(slot,0.57)))
	poly([-3,-3.4,3,0,-3,3.4,-1,0],tone)
	draw_set_transform(Vector2.ZERO)
	draw_circle(end,23,Color(INK,0.86))
	planet(end,17)
	draw_arc(end,22,0,TAU,80,tone,0.85,true)
	if lit:
		for n in 4:
			var angle=age*0.45+n*PI/2
			draw_arc(end,25.5,angle,angle+0.84,20,tone,1.1,true)
	draw_line(end+Vector2(22,0),end+Vector2(31,0),tone,0.9)
	if routes[slot]:
		draw_circle(end,19,Color(INK,0.64))
		draw_line(end+Vector2(-6,0),end+Vector2(6,0),tone,2.4)

func draw_survey():
	var lit=selected==-1
	draw_line(PIN,PIN+Vector2(0,22),AMBER,1)
	draw_circle(PIN,14,INK)
	draw_arc(PIN,14,0,TAU,64,AMBER,1.2,true)
	draw_arc(PIN,17+sin(age*3)*1.6,0,TAU,64,Color(AMBER,0.9 if lit else 0.48),0.75,true)
	draw_set_transform(PIN)
	poly([-8,5,-2,-5,1,0,4,-4,9,5],AMBER)
	draw_circle(Vector2(2,-6),1.65,ICE)
	draw_set_transform(Vector2.ZERO)

func draw_ship(at,angle,thrust):
	draw_set_transform(at,angle)
	var plume=19+sin(age*23)*2+thrust*43
	for n in 3:
		var w=4.0-n
		poly([-26,-w,-30-plume*(1.0-n*0.28),0,-26,w],[Color("189ce7a9"),MINT,ICE][n])
	beam(Vector2(-28,0),MINT,3)
	draw_texture_rect(SCOUT,Rect2(-33,-22,66,44),false)
	draw_set_transform(Vector2.ZERO)

func _process(delta):
	super(delta)
	if kind=="bridge":
		var angle=(target(selected).y-HOME.y)*0.0034 if selected>=0 else 0
		pitch=lerpf(pitch,angle,1-exp(-12*delta))

func _draw():
	draw_texture_rect(SKY,Rect2(0,0,480,270),false)
	for i in 70:
		var p=Vector2(176+fposmod(i*73-age*(1+i%4),310),fposmod(i*137,270))
		box(p.x,p.y,0.8,0.8,Color(ICE,0.42+sin(i+age*1.6)*0.34))
	if kind=="launch":
		var t=smoothstep(0,1.08,age)
		var dest=target(selected)
		var p=course(selected,minf(1,t*2)) if t<=0.5 else dest.lerp(Vector2(545,dest.y),2*t-1)
		draw_ship(p,(dest.y-HOME.y)*0.006*(1-smoothstep(0.20,0.48,t)),t)
		return
	for i in 55:
		box(0,i,480,1,Color(INK,0.94*(1-smoothstep(19,55,i))))
		box(0,269-i,480,1,Color(INK,0.94*(1-smoothstep(15,55,i))))
	for n in capacity:
		var w=53.0/capacity
		box(317+n*w,12,w-1,6,AMBER if n<fuel else Color("35405a"))
	for i in routes.size(): draw_route(i)
	if survey: draw_survey()
	draw_ship(HOME+Vector2(0,1.5*sin(age*1.8)),pitch,0)
