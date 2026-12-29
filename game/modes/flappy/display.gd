extends Node2D

@export var shooting=false
const Fleet=preload("res://modes/shooting/fleet.gd")
var fleet_edit=[]
var fleet_row=0
var fleet_original=false
const Visuals=preload("res://modes/shooting/visuals.gd")
const ROCK=preload("res://assets/flight/C01.png")
const SAND=preload("res://assets/flight/C02.png")
const ICE=preload("res://assets/flight/C03.png")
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
var exit_offset=0.0

func advance_exit(delta):
	exit_offset+=maxf(1100.0,m.vx)*delta
	queue_redraw()
	return m.x+exit_offset-m.size.x*0.5>SCREEN.end.x
var debug_mode=0
var selection=0
var saved={}
var toast=""
var until=0
var rows={}
var stat_page=0
var trace=[]
var zoom=false
var section=0
var map_presses=[]
var map_note=""
var search_index=0
var search_total=7
var show_gaps=false
var play_rate=2
var rates=[0.25,0.5,1.0,2.0]

const ART={
	"M01":preload("res://assets/flight/M01.png"),
	"M02":preload("res://assets/flight/M02.png"),
	"M03":preload("res://assets/flight/M03.png"),
	"M04":preload("res://assets/flight/M04.png")}
const COLUMN=preload("res://assets/flight/G01.png")
const CAP=preload("res://assets/flight/G02.png")

func title():
	return stage.id.right(2)+"    /    "+stage.get("title","기본 비행")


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
		if stage.get("kind")=="free" and i%2: continue
		if m.field.canyon and i%3: continue
		var p=Vector2(fposmod(s.x-shift*(0.05 if far else 0.2),1920),s.y)
		var a=0.31+0.11*sin(m.t*1.7+i) if far else 0.35+0.25*s.z
		draw_circle(p,(1+s.z)*(0.5 if far else 1.0),Color(0.87,0.96,1,a),true,-1,true)
	if mode=="menu":
		var pos=Vector2(1340,495)
		for r in [246,321]:
			draw_arc(pos,r,0,TAU,160,Color("83efee33"),2,true)
		draw_arc(pos,321,-1.45,-0.3,80,MINT,4,true)
		draw_circle(pos+Vector2(321,0).rotated(-0.3),7,MINT)
		if shooting:
			ship(pos-Vector2(94,0),2.1*97.2/m.size.y,0)
			Visuals.missile(self,pos+Vector2(158,0),16,64)
			if stage.has("fleet"):
				for j in 3:
					var at=pos+Vector2(359,155*(j-1))
					if j==0: Visuals.turret(self,at,65,0.4,0)
					else: Visuals.drone(self,at,65,j)
			elif m.machine:
				Visuals.turret(self,pos+Vector2(366,0),113,0.65,0)
			elif m.hunt:
				Visuals.hunter(self,pos+Vector2(366,0),113,0.12,0,0)
			else:
				var target=m.field.pieces[0]
				var rect=m.field.masks[target.art].rect
				var sz=target.box.size*1.25
				Visuals.rock(self,ART[target.art],Rect2(pos+Vector2(372,0)-sz/2,sz),region(ART[target.art],Vector2(2048,2048),Rect2(rect[0],rect[1],rect[2],rect[3])),target)
		else: ship(pos,2.95*97.2/m.size.y,0)
	elif mode not in ["settings","stats","map","search","fleet"]:
		if shooting: Visuals.sparks(self,m)
		if stage.has("fleet") or stage.get("enemy")=="mixed":
			for u in m.hunt.units: Visuals.draw_hunt(self,m,debug_mode>=2 or mode=="frame",u)
		elif m.hunt: Visuals.draw_hunt(self,m,debug_mode>=2 or mode=="frame")
		draw_field(shift)
		if shooting: Visuals.fire_layer(self,m)
		if stage.has("fleet") or stage.get("enemy")=="mixed":
			for u in m.hunt.units: Visuals.draw_machine(self,m,debug_mode>=2 or mode=="frame",u)
		elif m.machine: Visuals.draw_machine(self,m,debug_mode>=2 or mode=="frame")
		for side in ([] if m.field.canyon else [0,1]):
			var intensity=m.warning((m.y if side==0 else 1080-m.y)-m.radius.y)
			if intensity<=0: continue
			var y=1080*side
			var d=m.warning_distance*(1-2*side)
			var col=Color(1,0.02,0.06,intensity)
			var clear=Color(1,0.02,0.06,0)
			draw_polygon([Vector2(0,y),Vector2(1920,y),Vector2(1920,y+d),Vector2(0,y+d)],[col,col,clear,clear])
		ship(Vector2(m.x+exit_offset,m.y),1,m.flame())
		if debug_mode>=2 or mode=="frame": diagnostics()
		if m.outcome in ["machine","enemy_shot","predator","top","bottom","crack","meteor","gate","floor","ceiling"]:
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
	for y in ([] if m.field.canyon else [m.radius.y+m.warning_distance,1080-m.radius.y-m.warning_distance]):
		draw_dashed_line(Vector2(0,y),Vector2(1920,y),Color.GOLD,2,13)
	if debug_mode==3 or mode=="frame":
		for i in range(1,121):
			var sy=m.sample(m.t+i/60.0)[0]
			if sy<m.radius.y or sy>1080-m.radius.y: break
			if i%2==0: draw_circle(pos+Vector2(m.vx*i/60.0,sy-m.y),3,Color.SKY_BLUE)

func front():
	if mode=="menu":
		label("HOMEWARD   /   ODYSSEY",136,116,26,MINT,0,true)
		label("FLIGHT LAB     •     0.13.0",1784,116,24,SOFT,1,true)
		label("↑  "+title()+"    ↓",140,318,37,MINT)
		if shooting:
			label("SHOOTING",126,464,132,WHITE,0,true)
			label(("장애물을 피해 %d초간 생존하세요." if stage.has("fleet") and stage.fleet[0]==0 else "함선과 주황색 미사일을 피해 %d초간 생존하세요." if m.machine else "포식자를 쏘거나 돌진을 피해 %d초간 생존하세요." if m.hunt else "균열 암석을 깨거나 피하며 %d초간 비행하세요.")%stage.duration,142,540,32)
			label("SPACE  상승 + 발사      ↑ ↓  스테이지      ← →  속도",142,596,29,SOFT)
			if stage.has("extra") and not stage.has("fleet"):
				label("조기 처치 시 추가 등장    ·    "+stage.extra.label+("     /     C  고정 편성" if m.machine else ""),142,831,26,WHITE)
			elif m.machine:
				var config=stage.get("fleet",Fleet.defaults(stage))
				label("C  함선 설정     미사일 %d   수평 %d   타겟 %d   /   동시 최대 %d"%config,142,831,26,WHITE)
			label("주황  미사일     /     하늘  수평     /     보라  타겟" if stage.has("fleet") else "발사구 점등    /    0.5초 뒤 미사일 발사" if m.machine else "붉은 발광    /    0.5초 뒤 고정 위치로 돌진" if m.hunt else "청회색 운석   회피     /     붉은 균열   1발로 파괴",1340,799,26,SOFT,0.5)
		else:
			label("FLAPPY",126,464,152,WHITE,0,true)
			label(("암벽에 닿지 않고 %d초간 비행하세요." if m.field.canyon else "화면 경계와 장애물을 피해 %d초간 비행하세요.")%stage.duration,142,540,32)
			label("SPACE  상승      ↑ ↓  스테이지      ← →  속도",142,596,29,SOFT)
		label("V   자동 경로 검증      F8   항로 지도",142,887,26,MINT)
		if m.field.canyon: label("회색 천장     /     모래색 바닥",1340,799,26,SOFT,0.5)
		if stage.get("kind")=="free":
			label("자유 회피    ·    운석 %d개    ·    분기 %d곳"%[m.field.pieces.size(),m.field.forks.size()],1340,799,26,SOFT,0.5)
		panel(142,684,314,86,INK,MINT)
		label("‹       "+speed_name()+"       ›",299,741,35,MINT,0.5)
		label("%d px/s     ·     %.1f초 / 화면"%[m.vx,1920/m.vx],491,739,27,SOFT)
		label("ENTER    비행 시작",1340,908,33,MINT,0.5,true)
		label("←  →   속도 선택       F2   설정       F3   검수 %d/3       F4   재현       F6   프레임       F7   마지막 5초       F8   지도       F9   통계       ESC   메인"%debug_mode,960,1010,24,SOFT,0.5)
	elif mode=="search":
		label("항로 검증 중     %d / %d"%[search_index,search_total],960,525,56,MINT,0.5)
		label("ESC   취소",960,620,28,SOFT,0.5)
	elif mode=="fleet": draw_fleet()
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
			label("카운트다운 후 SPACE를 새로 누르면 상승과 동시에 발사합니다" if shooting else "카운트다운이 끝나면 새로 눌러 상승하세요",960,687,30,WHITE,0.5)
		if debug_mode or mode=="frame":
			panel(40,124,456,212)
			label("%s    %.3f s    /    %.0f px"%[speed_name(),m.t,m.vx*m.t],65,166,25,MINT)
			label("속도   %.1f   /   %+.1f px/s"%[m.vx,m.vy],65,211,24)
			label("고도   %.1f     최소 여유   %.1f"%[1080-m.y,m.min_gap],65,257,24)
			label("위   %.1f      아래   %.1f px"%[m.y-m.radius.y,1080-m.y-m.radius.y],65,303,24)
		if review!="":
			panel(485,956,950,78,Color("071325df"),Color("334e69"))
			label(review+"    "+str(rates[play_rate])+"×"+"   , / .   속도     "+("←  →  이동     ESC  닫기" if mode=="frame" else "ESC  일시정지"),960,1010,26,MINT,0.5)
		if shooting and (debug_mode or mode=="frame"):
			label("발사 %d    파괴 %d"%[m.combat.fired,m.combat.destroyed.size()] if m.combat.enabled else "회피 검증 · 공격 꺼짐",65,379,24,MINT)
		if dim>0: overlay.draw_rect(SCREEN,Color(0,0,0,dim*0.6))
		if mode=="pause":
			panel(522,395,876,290)
			label("일시정지",960,519,59,WHITE,0.5)
			label("ENTER  계속하기      ESC  비행 중단",960,610,31,MINT,0.5)
		if mode=="result":
			var win=m.outcome=="success"
			panel(474,258,972,564)
			label(title()+"      •      "+speed_name()+"    "+review,960,340,25,SOFT,0.5)
			label("비행 성공" if win else ({"machine":"기계 함선","enemy_shot":"적 미사일","predator":"포식자","crack":"균열 암석","ceiling":"천장","floor":"바닥","gate":"게이트","meteor":"운석","top":"상단 경계","bottom":"하단 경계"}.get(m.outcome,"")+" 충돌  "+" + ".join(m.hit_ids)),960,448,49,MINT if win else RED,0.5)
			label("%.2f%%     /     %.3f s"%[100.0 if win else mini(9999,int(pct*10000))/100.0,m.t],960,546,47,WHITE,0.5,true)
			label("이동 거리   %.1f px"%(m.vx*m.t) if win else "화면 접촉점   (%d, %d)      수직 속도   %+.1f px/s"%[m.contact.x,m.contact.y,m.vy],960,618,28,SOFT,0.5)
			if stage.has("fleet"): label("등장  미사일 %d · 수평 %d · 타겟 %d     /     격추 %d     적 발사 %d"%[m.hunt.counts[0],m.hunt.counts[1],m.hunt.counts[2],m.hunt.kills,m.hunt.emitted],960,678,24,MINT,0.5)
			elif stage.has("extra"): label("총 등장 %d    /    추가 등장 %d    /    격추 %d    /    이탈 %d"%[m.hunt.spawned,m.hunt.extra_count,m.hunt.kills,m.hunt.escaped],960,678,25,MINT,0.5)
			elif m.machine: label("함선 격추 %d    이탈 %d    |    적 발사 %d발    적이 파괴한 암석 %d개"%[m.hunt.kills,m.hunt.escaped,m.hunt.emitted,m.hunt.broken],960,678,25,MINT,0.5)
			elif m.hunt: label("포식자    격추 %d    운석 차단 %d    이탈 %d    |    암석 파괴 %d"%[m.hunt.kills,m.hunt.blocked,m.hunt.escaped,m.combat.destroyed.size()],960,678,25,MINT,0.5)
			elif shooting: label("발사 %d발     균열 암석 %d개 파괴"%[m.combat.fired,m.combat.destroyed.size()] if m.combat.enabled else "회피 검증 · 공격 꺼짐",960,678,26,MINT,0.5)
			label("ENTER  다시 비행      ESC  목록      F7  마지막 5초",960,744,29,MINT,0.5)
	if Time.get_ticks_msec()<until: label(toast,960,940,28,MINT,0.5)

func fits_fleet(data=stage,config=fleet_edit):
	if config[0]+config[1]+config[2]==0: return true
	for speed in ["normal","fast"]:
		if Fleet.schedule(data,speed=="fast",config,1920.0/tuning.values[speed]).is_empty(): return false
	return true

func draw_fleet():
	panel(208,68,1504,938)
	label("함선 설정",296,174,50,WHITE,0,true)
	label(title()+"     /     일반 · 고속 공통",1622,171,28,SOFT,1)
	label("고정 편성은 추가 등장을 끕니다. D로 기본 일정과 추가 등장을 복원하세요." if stage.has("extra") else "한 판에 등장할 수를 종류별로 정하세요.  0으로 설정하면 해당 종류는 등장하지 않습니다.",296,238,26,SOFT)
	var notes=["고도를 바꾸며 반복 사격한 뒤 이탈","발사 없이 처음 높이로 직진","등장 순간 기체 위치로 직진 · 발사 없음","같은 순간 화면에 있는 함선 수의 상한"]
	for i in 4:
		var y=342+i*107
		var color=Fleet.COLORS[i] if i<3 else MINT
		if i==fleet_row: panel(278,y-60,1364,92,Color("102e46"),color,14)
		overlay.draw_circle(Vector2(334,y-12),9,color)
		label(Fleet.NAMES[i] if i<3 else "동시 최대",372,y,34,color,0,true)
		label(notes[i],660,y,26,WHITE)
		label("‹     %d척     ›"%fleet_edit[i],1475,y,31,WHITE,0.5,true)
	var total=fleet_edit[0]+fleet_edit[1]+fleet_edit[2]
	var status="기본 일정" if fleet_original else "사용자 설정"
	var fits=fleet_original or fits_fleet()
	label(("%s     /     총 %d척"%[status,total]) if fits else "시간 부족    ·    등장 수를 줄이거나 동시 최대 수를 높이세요",298,770,29,MINT if fits else RED)
	label("1  미사일만       2  수평만       3  타겟만       4  혼합       D  기본 일정 복원",298,845,27,SOFT)
	label("↑ ↓  항목       ← →  수량       ENTER  저장 및 적용       ESC  취소",298,910,27,WHITE)

func draw_settings():
	panel(400,55,1120,966)
	label("비행 설정",484,150,49,WHITE,0,true)
	label("←  →  조정      ↑  ↓  항목 선택",1436,141,26,SOFT,1)
	for i in tuning.fields.size():
		var k=tuning.fields.keys()[i]
		var y=213+i*(49 if shooting else 58)
		if selection==i: panel(462,y-37,996,48,Color("133347"),MINT,10)
		label(tuning.fields[k][0],490,y,28)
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
		label( "6개 구간별 실패     "+str(r.failures),400,540,30,RED)
		label("총 입력 %d회       초당 %.2f회"%[r.inputs,r.inputs/maxf(0.001,r.seconds)],400,629,30)
		label("상단 / 중앙 / 하단 체류  (초)      %.1f     %.1f     %.1f"%[r.bins[0]/60.0,r.bins[1]/60.0,r.bins[2]/60.0],400,710,30)
		if r.has("enemy_fire"): label("격추 %d    적 발사 %d발    함선 충돌 %d회    미사일 피격 %d회"%[r.kills,r.enemy_fire,r.get("machine",0),r.get("enemy_shot",0)],400,780,25,SOFT)
		elif r.has("kills"): label("격추 %d    운석 차단 %d    포식자 충돌 %d회    암석 파괴 %d"%[r.kills,r.blocked,r.get("predator",0),r.destroyed],400,780,25,SOFT)
		elif shooting: label("발사 %d발    파괴 %d개    운석 충돌 %d회    균열 암석 충돌 %d회"%[r.shots,r.destroyed,r.meteor,r.get("crack",0)],400,780,25,SOFT)
		elif r.get("floor",0)+r.get("ceiling",0)>0:
			label("천장 %d회    바닥 %d회     최다 충돌   %s"%[r.ceiling,r.floor,most_hits(r.hits)],400,780,25,SOFT)
		else: label("운석 %d회    게이트 %d회     최다 충돌   %s"%[r.get("meteor",0),r.get("gate",0),most_hits(r.get("hits",{}))],400,780,25,SOFT)
	label("←  →   속도·설정별 기록       ESC   돌아가기",400,858,27,MINT)


func most_hits(hits):
	var name="—"
	var n=0
	for id in hits:
		if hits[id]>n:
			n=hits[id]
			name=id+"  "+str(n)+"회"
	return name

func draw_field(shift):
	var delta=Vector2(m.x-shift,0)
	if m.field.canyon:
		draw_canyon(delta)
		return
	for part in m.field.pieces:
		if m.field.destroyed.has(part.id): continue
		var box:Rect2=part.box
		box.position+=delta
		if box.end.x<0: continue
		if box.position.x>1920: break
		if part.art=="gate":
			var w=box.size.x
			var h=minf(box.size.y,w*0.375)
			var y=box.position.y if part.side else box.end.y-h
			var remain=box.size.y-h
			while remain>0:
				var amount=minf(w,remain)
				var py=y+h+remain-amount if part.side else y-remain
				draw_texture_rect_region(COLUMN,Rect2(box.position.x,py,w,amount+0.5),Rect2(0,0,COLUMN.get_width(),COLUMN.get_height()*amount/w))
				remain-=amount
			draw_texture_rect(CAP,Rect2(box.position.x,y,w,-h if part.side else h),false)
			var line_y=y+h*(0.068 if part.side else 0.932)
			for size in [14,23,32]:
				draw_line(Vector2(box.position.x+w*0.26,line_y),Vector2(box.end.x-w*0.26,line_y),Color(1,0.55,0.1,0.09),size,true)
		else:
			var tex=ART[part.art]
			var a=m.field.masks[part.art].rect
			var source=region(tex,Vector2(2048,2048),Rect2(a[0],a[1],a[2],a[3]))
			if shooting: Visuals.rock(self,tex,box,source,part)
			else: draw_texture_rect_region(tex,box,source)
	if debug_mode>=2 or mode=="frame":
		draw_set_transform(delta)
		for part in m.field.pieces:
			if m.field.destroyed.has(part.id): continue
			if part.box.end.x+delta.x<0 or part.box.position.x+delta.x>1920: continue
			var path:PackedVector2Array=part.poly.duplicate()
			path.append(path[0])
			draw_polyline(path,Color.ORANGE,2,true)
			draw_string(heavy,part.box.get_center(),part.id,HORIZONTAL_ALIGNMENT_LEFT,-1,23,WHITE)
		draw_set_transform(Vector2.ZERO)

func draw_map():
	var free=shooting or stage.get("kind")=="free"
	var lanes=m.field.lanes
	var span=m.field.total
	var origin=0.0
	var subtitle=map_note
	if zoom and not lanes.is_empty():
		var lane=lanes[section]
		span=2880.0
		origin=clampf(lane.x-span/2,0,m.field.total-span)
		if m.field.canyon:
			subtitle="구역 %02d / %02d     최소 폭 %.0f px     최대 경사 %.1f°     최대 단차 %.0f px"%[lane.id,lanes.size(),lane.gap,lane.slope,lane.step]
		elif free:
			var sizes=m.field.groups[section]
			subtitle="구역 %02d / %02d    소 %d   중 %d   대 %d    점유율 %.1f%%    ·    %s"%[section+1,lanes.size(),sizes[0],sizes[1],sizes[2],100*m.field.occupancy[section],map_note.get_slice("·",1)]
		else: subtitle="통로 %02d / %02d     폭 ≥ %d px     길이 %d px     앞 여백 %d px     중심 Y %d"%[lane.id,lanes.size(),lane.gap,lane.right-lane.left,lane.space,lane.mid]
	label(title()+"     "+speed_name(),120,106,48)
	label(subtitle,120,175,27,MINT)
	label("F10   PNG 저장",1800,101,26,SOFT,1)
	panel(120,224,1680,612)
	var ratio=Vector2(1680/span,612.0/1080)
	var base=Vector2(120-origin*ratio.x,224)
	if free: draw_analysis(base,ratio,origin,span)
	for part in m.field.pieces:
		if part.box.end.x<origin or part.box.position.x>origin+span: continue
		if m.field.canyon:
			map_wall(part,base,ratio)
			continue
		var points=PackedVector2Array()
		var clipped=Geometry2D.intersect_polygons(part.poly,PackedVector2Array([Vector2(origin,0),Vector2(origin+span,0),Vector2(origin+span,1080),Vector2(origin,1080)]))
		for poly in clipped:
			points.clear()
			for p in poly: points.append(base+p*ratio)
			if points.size()>2:
				var color=Color("467394") if part.art=="gate" else Color("756881")
				if free and m.field.overlaps.has(part.id): color=Color("9368bd")
				if shooting: color=(Color("78454a") if m.field.destroyed.has(part.id) else RED) if part.red else Color("638fbd")
				overlay.draw_colored_polygon(points,color)
		if zoom and free:
			var p=part.box.get_center()*ratio+base
			if p.x>=155 and p.x<=1765:
				label(part.id,p.x,clampf(p.y,251,826),18,WHITE,0.5,true)
	for lane in lanes:
		var x=base.x+lane.x*ratio.x
		if x<120 or x>1800: continue
		if free:
			var amount=m.field.density[lane.id-1]
			label(str(amount),x,216,21,Color.ORANGE if amount>=7 else SOFT,0.5)
			continue
		label(str(lane.id),x,214,16,SOFT,0.5)
		if zoom and not m.field.canyon:
			var center=224+lane.mid*ratio.y
			overlay.draw_dashed_line(Vector2(x,center-lane.gap*ratio.y/2),Vector2(x,center+lane.gap*ratio.y/2),Color.GOLD,2,8)
	for i in 7:
		var x=120+280*i
		overlay.draw_line(Vector2(x,224),Vector2(x,836),Color("88bed52a"),2)
		label("%.1f s"%((origin+span*i/6)/m.vx),x,885,22,SOFT,0.5)
	for y in ([] if m.field.canyon else [m.radius.y,1080-m.radius.y]):
		overlay.draw_line(Vector2(120,224+y*ratio.y),Vector2(1800,224+y*ratio.y),RED,2)
	var path=PackedVector2Array()
	for i in range(maxi(0,ceili(origin*60/m.vx)),mini(trace.size()+1,1+floori((origin+span)*60/m.vx))):
		path.append(base+Vector2(i*m.vx/60,trace[i-1] if i else 540)*ratio)
	if path.size()>1: overlay.draw_polyline(path,MINT,3,true)
	for k in map_presses:
		var i=int(k)
		if i>=trace.size(): break
		var p=base+Vector2(i*m.vx/60,trace[i-1] if i else 540)*ratio
		if p.x>=120 and p.x<=1800: overlay.draw_circle(p,4,Color.GOLD)
	if m.outcome!="" and m.outcome!="success":
		var hit=base+Vector2(m.vx*m.t+m.contact.x-m.x,m.contact.y)*ratio
		if hit.x>=120 and hit.x<=1800: overlay.draw_circle(hit,9,RED)
	elif m.field.closest_id!="":
		var x=base.x+m.field.closest_x*ratio.x
		if x>=120 and x<=1800: overlay.draw_dashed_line(Vector2(x,224),Vector2(x,836),Color.ORANGE,2,6)
	if free:
		var legend="구역별 운석 수    /    보라  중첩    /    하늘선  분기    /    G  틈과 반복 고도 검사"
		if m.hunt:
			for wave in m.hunt.waves:
				var x=base.x+wave.at*m.vx*ratio.x
				if x<120 or x>1800: continue
				for y in wave.heights:
					overlay.draw_circle(Vector2(x,base.y+y*ratio.y),4,Fleet.COLORS[wave.get("kind",0)])
			if m.machine:
				for ev in m.combat.events:
					if ev[1]!="enemy_fire": continue
					var px=base.x+ev[0]*m.vx*ratio.x
					if px>=120 and px<=1800: overlay.draw_circle(Vector2(px,base.y+ev[5]*ratio.y),5,RED)
			legend="주황 점  함선 등장 후보    /    붉은 점  적 발사 시각과 높이    /    노란 점  입력" if m.machine else "주황 점  첫 노출 시각과 후보 높이    /    노란 점  입력    /    G  틈 검사"
		elif shooting: legend="청회색  운석   /   붉은색  균열 암석   /   암적색  파괴됨   /   노란 점  입력   /   G  틈 검사"
		if show_gaps: legend="초록  25% 이상     하늘  20~25%     노랑  5~20%     빨강  5% 이하     주황 점  반복 고도 후보"
		label(legend,960,950,24,SOFT,0.5)
	elif m.field.canyon: label("회색  천장    모래색  바닥    노란 점  상승 입력    주황선  최소 여유    붉은 점  접촉",960,950,24,SOFT,0.5)
	else: label("노란 점  상승 입력     주황선  장애물 최소 여유     붉은 점  충돌 위치",960,950,24,SOFT,0.5)
	label("↑ ↓  확대 / 전체       ← →  구간 선택       ENTER  재생       R  구간 반복       ESC  목록",960,1014,26,MINT,0.5)


func draw_analysis(base,ratio,origin,span):
	var field=m.field
	if show_gaps:
		for i in range(ceili(origin/24),mini(field.gaps.size(),ceili((origin+span)/24))):
			for slot in field.gaps[i]:
				var h=slot.y-slot.x
				var color=MINT if h>=270 else (Color.SKY_BLUE if h>=216 else (Color.GOLD if h>54 else RED))
				color.a=0.09 if h>=270 else 0.35
				var pos=base+Vector2(i*24,slot.x)*ratio
				overlay.draw_rect(Rect2(pos,Vector2(minf(1800-pos.x,24*ratio.x+0.2),h*ratio.y)),color)
		for point in field.bands:
			if point.x>=origin and point.x<=origin+span:
				overlay.draw_circle(base+point*ratio,4,Color.ORANGE)
	for f in field.forks:
		if f[0]<origin or f[0]>origin+span: continue
		var x=base.x+f[0]*ratio.x
		overlay.draw_dashed_line(Vector2(x,224),Vector2(x,836),Color("62bce0aa"),2,9)


func map_wall(part,base,ratio):
	var a=base+part.poly[0]*ratio
	var b=base+part.poly[1]*ratio
	var color=Color("ffcc86") if part.side else Color("d5dae8")
	if b.x>a.x:
		if a.x<120: a=a.lerp(b,(120-a.x)/(b.x-a.x))
		if b.x>1800: b=a.lerp(b,(1800-a.x)/(b.x-a.x))
		if b.x-a.x<0.001: return
		var wall=836 if part.side else 224
		overlay.draw_colored_polygon([a,b,Vector2(b.x,wall),Vector2(a.x,wall)],Color("6c4d44") if part.side else Color("49516a"))
	overlay.draw_line(a,b,color,2,true)

func draw_canyon(delta):
	var visible_parts=[]
	for part in m.field.pieces:
		if part.box.end.x+delta.x<0: continue
		if part.box.position.x+delta.x>1920: break
		visible_parts.append(part)
		if part.box.size.x==0: continue
		var uv=PackedVector2Array()
		var shape=PackedVector2Array()
		for vertex in part.poly:
			shape.append(vertex+delta)
			uv.append(vertex/600.0)
		draw_polygon(shape,[Color.WHITE,Color.WHITE,Color("7c758b"),Color("7c758b")],uv,ROCK)
		var a=shape[0]
		var b=shape[1]
		var depth=Vector2(0,104 if part.side else -104)
		var v=0.001 if part.side else 0.999
		var u0=part.poly[0].x/832.0
		var u1=part.poly[1].x/832.0
		var strip=SAND if part.side else ICE
		for j in 2:
			var start=0.0 if j==0 else 0.4
			var end=0.4 if j==0 else 1.0
			var v0=lerpf(v,1-v,start)
			var v1=lerpf(v,1-v,end)
			var fade=Color(1,1,1,0) if j else Color.WHITE
			draw_polygon([a+depth*start,b+depth*start,b+depth*end,a+depth*end],
				[Color.WHITE,Color.WHITE,fade,fade],
				[Vector2(u0,v0),Vector2(u1,v0),Vector2(u1,v1),Vector2(u0,v1)],strip)
	for part in visible_parts:
		var a=part.poly[0]+delta
		var b=part.poly[1]+delta
		var color=Color("ffda98") if part.side else Color("eeeaf5")
		var step=part.box.size.x==0
		draw_line(a,b,color,4 if step else 1.5,true)
		if debug_mode>=2 or mode=="frame":
			draw_line(a,b,Color.ORANGE,3,true)
			if step or int(part.id.substr(1))%4==0:
				draw_string(heavy,a+Vector2(2,30 if part.side else -10),part.id,HORIZONTAL_ALIGNMENT_LEFT,-1,19,WHITE)
