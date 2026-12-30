extends Control
# UI only. Read the committed voyage and send actions through the main controller.
const CABIN=preload("res://assets/campaign/cockpit.jpg")
const ICE=Color("eef8fc")
const AQUA=Color("84f6e0")
const GOLD=Color("ffcf87")
const WARN=Color("ffa091")
const DIM=Color("aebeca")
const INK=Color("08141f")
const ACTION={"RUN":"지표 이동","FLAPPY":"회피 비행","SHOOTING":"교전"}
const COMMANDS={
	"RUN":"Space로 점프 · 공중에서 한 번 더 점프",
	"FLAPPY":"Space를 누를 때마다 상승 · 틈새로 비행",
	"SHOOTING":"Space로 상승과 발사 · 공격을 피해 돌파"
}
const CHAPTER=["","","만남","의문과 불안","진실과 갈등","귀환"]
var age=0.0
var in_transit=false
var ui
var buttons=[]
var survey
var pager
var journal
var selected=0
var hint
var voice
var text_body
var fuel=0
var capacity=5
var receiver=false

class Command extends Button:
	var detail
	var context=""
	var report=""
	var role=""
	var marker=Vector2.ZERO

	func _has_point(point):
		return Rect2(Vector2.ZERO,size).has_point(point) or (marker!=Vector2.ZERO and marker.distance_to(position+point)<63)

func _init():
	size=Vector2(1920,1080)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if DisplayServer.get_name()=="headless": set_process(false)

func _process(delta):
	age+=delta
	queue_redraw()

func caption(value,x,y,w,h,px,tint=ICE,parent=self):
	var l=Label.new()
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",ui.font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_shadow_color",Color("000000df"))
	l.add_theme_constant_override("shadow_offset_y",2)
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text=value
	parent.add_child(l)
	return l

# Korean autowrap may split off a final syllable. Prefer whole words,
# keeping explicit dialogue breaks and letting the font set the line width.
static func wrap_words(font,text,width,px):
	var lines=PackedStringArray()
	for paragraph in text.split("\n"):
		var row=""
		for word in paragraph.split(" ",false):
			var longer=word if not row else row+" "+word
			if row and font.get_string_size(longer,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
				lines.append(row)
				row=word
			else: row=longer
		lines.append(row)
	return "\n".join(lines)

func fit(line,max_height):
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var original=line.text
	var px=line.get_theme_font_size("font_size")
	if not receiver: line.text=wrap_words(ui.font,original,line.size.x-6,px)
	while line.get_combined_minimum_size().y>max_height and px>22:
		px-=1
		line.add_theme_font_size_override("font_size",px)
		if not receiver: line.text=wrap_words(ui.font,original,line.size.x-6,px)
	line.size.y=max_height

func panel(edge,fill):
	var style=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.border_width_left=5
	style.border_width_bottom=1
	style.content_margin_left=28
	style.content_margin_right=12
	style.set_corner_radius_all(3)
	return style

func command(title,detail,rect,callback,blocked=false,tone=AQUA,px=31,actionable=true):
	var b=Command.new()
	b.position=rect.position
	b.size=rect.size
	b.text=title
	b.clip_text=true
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.disabled=blocked
	if blocked or not actionable: b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_FORBIDDEN if blocked else Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",ui.font)
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_color_override("font_disabled_color",Color("d2b7b6"))
	b.add_theme_stylebox_override("normal",panel(Color(tone,0.52),Color("081520db")))
	b.add_theme_stylebox_override("disabled",panel(Color(WARN,0.6),Color("24131bdd")))
	var focus=panel(tone,Color("433018f2") if tone==GOLD else Color("103941f5"))
	for k in ["hover","pressed","focus","hover_pressed"]: b.add_theme_stylebox_override(k,focus)
	for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: b.add_theme_color_override(k,ICE)
	b.detail=caption(detail,0,0,rect.size.x-26,rect.size.y,24,WARN if blocked else tone,b)
	b.detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var space=rect.size.x-56-b.detail.get_combined_minimum_size().x
	while px>22 and ui.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>space:
		px-=1
		b.add_theme_font_size_override("font_size",px)
	ui.page.add_child(b)
	b.pressed.connect(ui.invoke.bind(ui.page.get_instance_id(),callback))
	if not blocked and actionable:
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(focused.bind(b))
		if not ui.first: ui.first=b
	return b

func focused(b):
	selected=-1 if b==survey else buttons.find(b)
	if receiver:
		voice.text=b.role
		text_body.text=b.report
		fit(text_body,126)
	hint.text=b.context
	hint.add_theme_color_override("font_color",GOLD if b==survey else DIM)
	queue_redraw()

func instruments():
	var s=ui.trip.state
	# Keep the completed leg on the receipt, with fuel and gear after settlement.
	var r=ui.stage.state.run if ui.stage and ui.stage.receipt else s.run
	fuel=int(s.fuel)
	var cfg=ui.trip.arc.cfg
	capacity=int(cfg.capacity)
	var region="%d막    %s"%[r.act,CHAPTER[int(r.act)]]
	if r.leg and r.step<ui.trip.arc.steps(r): region+="      /      항해  %d / %d"%[r.step+1,ui.trip.arc.steps(r)]
	caption(region,72,34,760,58,27)
	caption("연료    %d / %d"%[fuel,capacity],172,902,330,48,30,GOLD if fuel else WARN)
	for i in cfg.gear.size():
		var k=cfg.gear[i]
		var lamp=caption(cfg.gear_names[i],780+(i%2)*242,927+floori(i/2.0)*55,225,50,23,AQUA if s.flags[k] else Color("8b9498"))
		lamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func begin(host):
	ui=host
	ui.stack.hide()
	ui.page.add_child(self)
	ui.page.move_child(self,0)
	instruments()
	journal=command("항해 일지","",Rect2(1370,938,198,68),ui.cockpit_log,false,GOLD,26,false)
	ui.menu_key()
	voice=caption("",344,296,960,55,28,AQUA)
	text_body=caption("",278,352,922,124,35)
	text_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint=caption("",278,746,1375,50,25,DIM)

func banner(note):
	var l=caption(note,355,196,1210,86,26,GOLD)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal",panel(Color(GOLD,0.42),Color("091520eb")))
	fit(l,86)

func finish(note):
	if note: banner(note)
	if ui.first: ui.first.grab_focus()

func landing():
	var s=ui.trip.state
	var res=ui.trip.voyage.policy.exploration.resources[int(s.planet)]
	var amount=mini(capacity-fuel,res.rewards[-1])
	var gain="최대 +%d칸"%amount if amount else "연료 가득 참"
	survey=command("착륙해 연료 찾기",gain,Rect2(1240,613,440,83),ui.choose.bind(-1),false,GOLD,28)
	survey.marker=Vector2(1452,414)
	survey.role="지표 탐사"
	survey.report="이곳에 내리면 연료를 모을 수 있다.\n출발하기 전, 한 번만 다녀올 수 있다."
	if not amount: survey.report="연료가 가득 찼다. 지금 내려가도 더 싣지는 못한다."
	survey.context="자원 %s    ·    완주 시 연료 %d칸 중 %d칸 충전    ·    Space로 두 번까지 점프"%[res.name,res.rewards[-1],amount]
	if amount==res.rewards[-1]: survey.context="자원 %s    ·    완주 시 연료 +%d    ·    Space로 두 번까지 점프"%[res.name,amount]
	if not amount: survey.context="탐험 기회 1회    ·    Space로 두 번까지 점프"
	if not fuel: survey.context="연료가 없습니다. 탐험으로 연료를 보충하세요.    ·    Space로 점프"

func turn_page(number,count,callback):
	pager=command("다른 선택","%d / %d"%[number,count],Rect2(1270,728,320,57),callback,false,AQUA,24)
	pager.role="성간 나침반"
	pager.report="다른 방향에서 들어오는 신호를 살펴본다."

func navigate(host,note,offset):
	host.screen("","","")
	begin(host)
	receiver=true
	var s=ui.trip.state
	var opts=ui.trip.options()
	var end=mini(offset+2,opts.size())
	var can_land=ui.trip.can_explore()
	var leg=ui.trip.arc.cfg.legs[s.node]
	var beat=leg.beats[s.run.step] if leg.has("beats") else ("태양계 좌표에 기수를 맞춘다." if s.flags.get("solar_coords",false) else "태양계로 돌아갈 단서를 찾는다.")
	if note: beat=note
	banner(beat)
	for i in range(offset,end):
		var o=opts[i]
		var cost="연료 미확인" if fuel else "연료 없음"
		if o.has("cost"):
			var left=fuel-o.cost
			cost="연료 %d 사용   ·   %d 남음"%[o.cost,left] if left>=0 else "연료 %d 필요   ·   %d 부족"%[o.cost,-left]
		var b=command(o.get("action","잡히는 신호를 따라간다"),cost,Rect2(278,503+(i-offset)*99,910,82),ui.choose.bind(i),o.blocked)
		b.role="수신 중    /    성간 나침반" if s.flags.compass else "수신 불안정"
		b.report=o.get("report","나침반이 없다. 신호는 하나뿐이다. 얼마나 멀리 가야 할지는 알 수 없다.").replace(". ",".\n")
		b.context="출발하면 이 행성에 다시 내릴 수 없습니다." if can_land else "방향키로 선택    ·    Enter로 출발"
		buttons.append(b)
	if can_land: landing()
	elif s.run.jumps and s.run.step: caption("지표 탐사 완료",1350,635,350,60,28,GOLD)
	if opts.size()>2: turn_page(1+floori(offset/2.0),ceili(opts.size()/2.0),ui.show_scene.bind("",end%opts.size()))
	finish("")

func guidance(o,id):
	var text=COMMANDS.get(o.mode,"")
	if id=="CROSS": return text+"    ·    기체를 잃으면 이번 여행이 끝납니다."
	if o.get("risk",""): return text+"    ·    "+o.risk
	if o.mode: return text+"    ·    실패해도 항해 계속"
	if o.get("pending",false):
		return "교섭이 결렬되면 다른 행동을 선택합니다." if id=="2막-S13" else "지금까지의 구조 기록을 제시합니다."
	return ""

func conversation(stage,line):
	begin(stage.ui)
	var id=stage.state.node
	voice.text=line[0] if line[0] else stage.scene.title
	text_body.text=line[1]
	if stage.receipt:
		# Keep fuel and the travel counter separate from the response.
		voice.add_theme_color_override("font_color",GOLD)
	elif id=="CROSS":
		voice.add_theme_color_override("font_color",WARN)
	elif stage.cursor>0 and line[0]:
		voice.text+="     /     "+stage.scene.title
	fit(text_body,133 if stage.deciding else 212)
	if stage.reading:
		var label="다음"
		var go=stage.forward
		var help=""
		if stage.receipt:
			label="다음 신호를 확인한다" if ui.trip.arc.cfg.legs.has(ui.trip.state.node) else "계속"
			go=ui.after_receipt
			help=stage.facts
		elif stage.cursor==stage.pages.size()-1:
			var o=stage.options[0]
			label=o.label
			go=ui.choose.bind(0)
			help=guidance(o,id)
		var b=command(label,"›",Rect2(278,618,910,78),go)
		buttons.append(b)
		b.context=help
		stage.advance=b
	else:
		var end=mini(stage.start+3,stage.options.size())
		for i in range(stage.start,end):
			var o=stage.options[i]
			var mode=ACTION.get(o.mode,o.get("hint",""))
			var b=command(o.label,mode,Rect2(278,495+(i-stage.start)*78,922,68),stage.pick.bind(i),o.get("blocked",false),AQUA,29)
			b.context=guidance(o,id)
			buttons.append(b)
			stage.answers.append(b)
			if stage.remembered==i and not b.disabled: ui.first=b
		if stage.options.size()>3: turn_page(1+floori(stage.start/3.0),ceili(stage.options.size()/3.0),stage.turn.bind(end%stage.options.size()))
		if stage.survey_here:
			landing()
			stage.explorer=survey
	if stage.cursor>0:
		var back=command("다시 읽기","",Rect2(1435,496 if pager else 726,200,64),stage.previous,false,AQUA,24)
		back.alignment=HORIZONTAL_ALIGNMENT_CENTER
	var note=stage.note
	if not note and stage.info and stage.cursor==0 and not stage.receipt:
		if stage.info.begins_with("출발") or stage.info.begins_with("필수 비행"):
			if id!="CROSS" and not line[0]: voice.text="도착    /    "+stage.scene.title
			note=stage.info.split("  ·  자동 도착")[0]
		else: note=stage.info
	finish(note)

func transit(host,flight):
	ui=host
	in_transit=true
	ui.page.add_child(self)
	instruments()
	mouse_filter=Control.MOUSE_FILTER_STOP
	var s=ui.trip.state
	var title="항로 진입"
	var message="신호를 따라 이동 중"
	var help=""
	if flight:
		title="전방 경보"
		message="파편이 밀려온다. 틈새로 빠져나가자." if s.run.mode=="FLAPPY" else "무인 포대가 길을 막았다. 포대를 돌파하자."
		help=COMMANDS[s.run.mode]+"    ·    기체를 잃으면 이번 여행이 끝납니다."
	elif s.node=="END-bad":
		title="연료 고갈"
		message="엔진이 멎었다."
	caption(title,345,302,980,48,30,WARN if flight else AQUA)
	caption(message,278,383,1220,90,42)
	caption(help,278,504,1310,70,29,GOLD)

func _draw():
	draw_texture_rect(CABIN,Rect2(0,0,1920,1080),false)
	# Light on the windshield falls off before the planet and the metal frame.
	var xs=[140,275,1070,1550]
	var ys=[244,345,722,834]
	for i in 3:
		for j in 3:
			var pts=PackedVector2Array()
			var colors=PackedColorArray()
			for v in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var x=i+v.x
				var y=j+v.y
				pts.append(Vector2(xs[x],ys[y]))
				colors.append(Color(INK,0.66 if x in [1,2] and y in [1,2] else 0.0))
			draw_polygon(pts,colors)
	draw_instruments()
	for i in 12:
		var h=5+abs(sin(age*2.5+i*1.7)*sin(age*1.1+i))*22
		draw_rect(Rect2(277+5*i,324-h/2,3,h),AQUA)
	var radar=Vector2(675,925)
	var sweep=age*1.7
	draw_line(radar,radar+Vector2.from_angle(sweep)*64,Color(AQUA,0.66),2.5,true)
	if in_transit:
		for i in 64:
			var origin=Vector2(948,543)
			var v=Vector2.from_angle(i*2.4)*Vector2(680,265)
			var t=fposmod(age*1.3+0.717*i,1.0)
			draw_line(origin+v*t*t,origin+v*minf(1.0,t*t+0.2*t),Color(ICE,0.72*t),2,true)
		return
	for i in buttons.size():
		var pos=radar+Vector2.from_angle(-2.1+1.7*i)*40
		draw_circle(pos,7 if i==selected else 4,AQUA if not buttons[i].disabled else WARN)
	if survey:
		var mark=survey.marker
		var tone=GOLD if selected==-1 else Color(GOLD,0.72)
		for i in 4:
			var start=PI*i*0.5-0.31
			draw_arc(mark,41+sin(age*2)*3,start,start+0.62,16,tone,3,true)
		draw_circle(mark,5,tone)
		draw_line(mark+Vector2(0,48),Vector2(1452,612),Color(tone,0.65),1.8,true)

func draw_instruments():
	draw_rect(Rect2(145,892,362,134),Color("091115ef"))
	draw_rect(Rect2(145,892,362,134),Color("967957"),false,2)
	for i in capacity:
		var w=310.0/capacity
		draw_rect(Rect2(172+i*w,965,w-7,29),GOLD if i<fuel else Color("364047"))
	var s=ui.trip.state
	for i in 4:
		var ok=s.flags[ui.trip.arc.cfg.gear[i]]
		var p=Vector2(776+(i%2)*242,927+floori(i/2.0)*55)
		draw_rect(Rect2(p,Vector2(236,50)),Color("08151aed"))
		draw_circle(p+Vector2(19,25),6,AQUA if ok else Color("485557"))
	# The family photograph rests on the rim of the dashboard.
	draw_set_transform(Vector2(1682,937),0.16)
	draw_rect(Rect2(-69,-72,144,149),Color("070d18a0"))
	draw_rect(Rect2(-70,-78,140,148),Color("e0d2b8"))
	draw_rect(Rect2(-61,-69,122,110),Color("826471"))
	draw_circle(Vector2(27,-41),18,Color("ffd695"))
	for x in [-32,32,0]:
		var h=-23 if x else 3
		draw_circle(Vector2(x,h),14,Color("30293b"))
		draw_rect(Rect2(x-16,h+12,32,29-h),Color("30293b"))
	draw_set_transform(Vector2.ZERO)
