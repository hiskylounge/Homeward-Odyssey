extends Node2D

const BG=preload("res://assets/flight/BG01.png")
const SHIP=preload("res://assets/flight/SHIP.png")
const JET=preload("res://assets/flight/FLAME.png")
const INK=Color("0a1428")
const WHITE=Color("f3f7ff")
const MINT=Color("65f3de")
const SOFT=Color("a7bed8")
const RED=Color("ff6479")
const SCREEN=Rect2(0,0,1920,1080)
var font=SystemFont.new()
var heavy=SystemFont.new()
var overlay=Node2D.new()
var blur=ColorRect.new()
var stars=[]
var m
var tuning
var stage
var fast=false
var mode="menu"
var review=""
var dim=0.0
var age=0.0
var count=3
var debug_mode=0
var selection=0
var saved={}
var toast=""
var until=0
var rows={}
var stat_page=0
var trace=[]

func setup_art():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	font.font_names=["Malgun Gothic","Arial"]
	heavy.font_names=["Arial","Malgun Gothic"]
	heavy.font_weight=800
	var rng=RandomNumberGenerator.new()
	rng.seed=1701
	for i in 130:
		stars.append(Vector3(rng.randf_range(0,1920),rng.randf_range(0,1080),rng.randf_range(0,1)))
	blur.size=SCREEN.size
	blur.mouse_filter=Control.MOUSE_FILTER_IGNORE
	blur.material=ShaderMaterial.new()
	blur.material.shader=preload("res://modes/common/success.gdshader")
	add_child(blur)
	add_child(overlay)
	overlay.draw.connect(front)

func speed_name():
	return "고속" if fast else "일반"

func label(s,x,y,sz=28,c=WHITE,align=0,bold=false):
	var f=heavy if bold else font
	var p=Vector2(x-f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*align,y)
	overlay.draw_string_outline(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,5,Color(0.02,0.04,0.1,0.7))
	overlay.draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func panel(x,y,w,h,fill=Color("0a172cef"),edge=Color("334e69"),r=18):
	var box=StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(r)
	overlay.draw_style_box(box,Rect2(x,y,w,h))

func region(tex:Texture2D,source:Vector2,rect:Rect2)->Rect2:
	var ratio=tex.get_size()/source
	return Rect2(rect.position*ratio,rect.size*ratio)

func ship(pos,scale_factor,fire):
	var sz=m.size*scale_factor
	if fire>0:
		var length=sz.y*0.35*fire
		var width=sz.y*0.35*978/1389
		var nozzle=pos+Vector2(-sz.x*0.015,sz.y*0.485)
		draw_texture_rect_region(JET,Rect2(nozzle-Vector2(width/2,0),Vector2(width,length)),region(JET,Vector2(2048,2048),Rect2(535,343,978,1389)))
	draw_texture_rect_region(SHIP,Rect2(pos-sz/2,sz),region(SHIP,Vector2(2496,1664),Rect2(250,196,1996,1186)))

func _draw():
	var shift=m.vx*m.t
	# Mirrored neighbour keeps the nebula continuous.
	for i in 2:
		draw_texture_rect(BG,Rect2(i*1920-fmod(shift*0.02,3840),0,1920 if i==0 else -1920,1080),false)
	if shift*0.02>1920: draw_texture_rect(BG,Rect2(3840-fmod(shift*0.02,3840),0,1920,1080),false)
	for i in stars.size():
		var s=stars[i]
		var far=i<100
		var p=Vector2(fposmod(s.x-shift*(0.05 if far else 0.2),1920),s.y)
		var a=0.31+0.11*sin(m.t*1.7+i) if far else 0.35+0.25*s.z
		draw_circle(p,(1+s.z)*(0.5 if far else 1.0),Color(0.87,0.96,1,a),true,-1,true)
	if mode=="menu":
		var pos=Vector2(1340,495)
		for r in [246,321]:
			draw_arc(pos,r,0,TAU,160,Color("83efee33"),2,true)
		draw_arc(pos,321,-1.45,-0.3,80,MINT,4,true)
		draw_circle(pos+Vector2(321,0).rotated(-0.3),7,MINT)
		ship(pos,2.95*97.2/m.size.y,0)
	elif mode not in ["settings","stats","map"]:
		for side in [0,1]:
			var intensity=m.warning((m.y if side==0 else 1080-m.y)-m.radius.y)
			if intensity<=0: continue
			var y=1080*side
			var d=m.warning_distance*(1-2*side)
			var col=Color(1,0.02,0.06,intensity)
			var clear=Color(1,0.02,0.06,0)
			draw_polygon([Vector2(0,y),Vector2(1920,y),Vector2(1920,y+d),Vector2(0,y+d)],[col,col,clear,clear])
		ship(Vector2(m.x,m.y),1,m.flame())
		if debug_mode>=2 or mode=="frame": diagnostics()
		if m.outcome in ["top","bottom"]:
			draw_circle(m.contact,9,RED)
			draw_arc(m.contact,15+240*minf(age,0.5),0,TAU,80,Color(1,0.14,0.2,1-minf(age*2,1)),6,true)
			if age<0.15: draw_rect(SCREEN,Color(1,0,0,0.18))
	overlay.queue_redraw()

func diagnostics():
	var pos=Vector2(m.x,m.y)
	draw_rect(Rect2(pos-m.size/2,m.size),WHITE,false,2)
	var ellipse=PackedVector2Array()
	for i in 97: ellipse.append(pos+Vector2.from_angle(TAU*i/96)*m.radius)
	draw_polyline(ellipse,Color.GREEN,2,true)
	for y in [m.radius.y+m.warning_distance,1080-m.radius.y-m.warning_distance]:
		draw_dashed_line(Vector2(0,y),Vector2(1920,y),Color.GOLD,2,13)
	if debug_mode==3 or mode=="frame":
		for i in range(1,121):
			var sy=m.sample(m.t+i/60.0)[0]
			if sy<m.radius.y or sy>1080-m.radius.y: break
			if i%2==0: draw_circle(pos+Vector2(m.vx*i/60.0,sy-m.y),3,Color.SKY_BLUE)

func front():
	if mode=="menu":
		label("HOMEWARD   /   ODYSSEY",136,116,26,MINT,0,true)
		label("FLIGHT LAB     •     0.6.0",1784,116,24,SOFT,1,true)
		label("01    /    기본 비행",140,318,37,MINT)
		label("FLAPPY",126,464,152,WHITE,0,true)
		label("화면 위아래에 닿지 않고 60초간 비행하세요.",142,540,32)
		label("SPACE를 누를 때마다 상승합니다.",142,596,29,SOFT)
		panel(142,684,314,86,INK,MINT)
		label("‹       "+speed_name()+"       ›",299,741,35,MINT,0.5)
		label("%d px/s     ·     %.1f초 / 화면"%[m.vx,1920/m.vx],491,739,27,SOFT)
		label("ENTER    비행 시작",1340,908,33,MINT,0.5,true)
		label("←  →   속도 선택       F2   설정       F3   검수 %d/3       F4   재현       F6   프레임       F7   마지막 5초       F8   지도       F9   통계       ESC   메인"%debug_mode,960,1010,24,SOFT,0.5)
	elif mode=="settings": draw_settings()
	elif mode=="stats": draw_stats()
	elif mode=="map": draw_map()
	else:
		var pct=m.t/m.target
		panel(655,35,610,65,Color("071325de"),Color("293d59"),30)
		overlay.draw_line(Vector2(691,68),Vector2(1101,68),Color("304058"),12)
		if pct>0: overlay.draw_line(Vector2(691,68),Vector2(691+410*pct,68),MINT,12)
		label("%d%%"%(100 if m.outcome=="success" else mini(99,int(pct*100))),1229,79,32,WHITE,1,true)
		if count>0:
			label(str(count),960,574,146,MINT,0.5,true)
			label("카운트다운이 끝나면 새로 눌러 상승하세요",960,687,30,WHITE,0.5)
		if debug_mode or mode=="frame":
			panel(40,124,456,212)
			label("%s    %.3f s    /    %.0f px"%[speed_name(),m.t,m.vx*m.t],65,166,25,MINT)
			label("속도   %.1f   /   %+.1f px/s"%[m.vx,m.vy],65,211,24)
			label("고도   %.1f     최소 여유   %.1f"%[1080-m.y,m.min_gap],65,257,24)
			label("위   %.1f      아래   %.1f px"%[m.y-m.radius.y,1080-m.y-m.radius.y],65,303,24)
		if review!="": label(review+"    "+("←  →  이동     ESC  닫기" if mode=="frame" else "ESC  일시정지"),960,1010,26,MINT,0.5)
		if dim>0: overlay.draw_rect(SCREEN,Color(0,0,0,dim*0.6))
		if mode=="pause":
			panel(522,395,876,290)
			label("일시정지",960,519,59,WHITE,0.5)
			label("ENTER  계속하기      ESC  비행 중단",960,610,31,MINT,0.5)
		if mode=="result":
			var win=m.outcome=="success"
			panel(474,258,972,564)
			label("FLAPPY    /    01      •      "+speed_name()+"    "+review,960,340,25,SOFT,0.5)
			label("비행 성공" if win else ("상단 경계 충돌" if m.outcome=="top" else "하단 경계 충돌"),960,448,62,MINT if win else RED,0.5)
			label("%.2f%%     /     %.3f s"%[100.0 if win else mini(9999,int(pct*10000))/100.0,m.t],960,546,47,WHITE,0.5,true)
			label("이동 거리   %.1f px"%(m.vx*m.t) if win else "화면 접촉점   (%d, %d)      수직 속도   %+.1f px/s"%[m.contact.x,m.contact.y,m.vy],960,618,28,SOFT,0.5)
			label("ENTER  다시 비행      ESC  목록      F7  마지막 5초",960,744,29,MINT,0.5)
	if Time.get_ticks_msec()<until: label(toast,960,940,28,MINT,0.5)

func draw_settings():
	panel(400,55,1120,966)
	label("비행 설정",484,150,49,WHITE,0,true)
	label("←  →  조정      ↑  ↓  항목 선택",1436,141,26,SOFT,1)
	for i in tuning.FIELDS.size():
		var k=tuning.FIELDS.keys()[i]
		var y=240+i*58
		if selection==i: panel(462,y-40,996,55,Color("133347"),MINT,10)
		label(tuning.FIELDS[k][0],490,y,28)
		label("%.2f"%tuning.values[k],1420,y,28,MINT,1,true)
	label("D  기본값      L  불러오기      ENTER  저장 및 적용      ESC  취소",960,954,27,MINT,0.5)

func draw_stats():
	panel(300,128,1320,820)
	label("비행 통계",400,258,55)
	if rows.is_empty(): label("비행을 완료하면 기록이 표시됩니다.",400,424)
	else:
		var key=rows.keys()[stat_page]
		var r=rows[key]
		var n=float(r.runs)
		label("‹    "+key+"    ›     %d / %d"%[stat_page+1,rows.size()],1510,250,27,MINT,1)
		label("비행 %d회       성공률 %.1f%%       평균 %.2f초    /    %.2f%%"%[n,100*r.success/n,r.seconds/n,100*r.progress/n],400,370,32)
		label("경계 충돌       위 %d회      아래 %d회"%[r.top,r.bottom],400,461,32)
		label("10초 구간별 실패     "+str(r.failures),400,540,30,RED)
		label("총 입력 %d회       초당 %.2f회"%[r.inputs,r.inputs/maxf(0.001,r.seconds)],400,629,30)
		label("상단 / 중앙 / 하단 체류  (초)      %.1f     %.1f     %.1f"%[r.bins[0]/60.0,r.bins[1]/60.0,r.bins[2]/60.0],400,710,30)
	label("←  →   속도·설정별 기록       ESC   돌아가기",400,858,27,MINT)

func draw_map():
	label("01    /    비행 고도 기록",120,148,52)
	label(speed_name()+"      %.3f s"%m.t,1800,148,31,MINT,1)
	panel(120,224,1680,612)
	for i in 7:
		var x=120+280*i
		overlay.draw_line(Vector2(x,224),Vector2(x,836),Color("354962"),2)
		label(str(i*10)+" s",x,885,24,SOFT,0.5)
	for y in [m.radius.y,1080-m.radius.y]:
		overlay.draw_line(Vector2(120,224+y*612/1080),Vector2(1800,224+y*612/1080),RED,2)
	var path=PackedVector2Array([Vector2(120,530)])
	for i in trace.size(): path.append(Vector2(120+(i+1)*1680.0/3600,224+trace[i]*612/1080))
	if path.size()>1: overlay.draw_polyline(path,MINT,3,true)
	overlay.draw_circle(path[-1],8,RED if m.outcome!="success" else MINT)
	label("기체 중심 궤적      /      붉은 선은 충돌 고도          F10   지도 저장          ESC   돌아가기",960,994,27,SOFT,0.5)
