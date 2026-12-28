extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT]
func title(i):
	return "%d    %s"%[i+1,Route.LABELS[i]]
const WEATHER=["운석 없음","구간형","상시형"]
var settings_rect=Rect2(1110,107,334,84)
var air_rect=Rect2(1460,107,352,84)
func settings_button():
	draw_rect(air_rect,Color("13796f") if air_rect.has_point(get_local_mouse_position()) else Color("125557"))
	draw_rect(air_rect,TEAL,false,2)
	caption(1516,160,"F9    중력 · 바람",30,TEAL)
	draw_rect(settings_rect,Color("275870") if settings_rect.has_point(get_local_mouse_position()) else Color("17394b"))
	draw_rect(settings_rect,TEAL,false,2)
	caption(1150,160,"F8    상시형 운석",30,TEAL)


func card(i:int):
	return Rect2(108+i*576,240,552,208)

func slot(i:int):
	return Rect2(108+244*i,613,232,91)

const FROST=Color("96eaff")
func ice_button(i):
	return [Rect2(670,107,260,84),Rect2(942,107,72,84),Rect2(1026,107,72,84)][i]

func draw_ice():
	if not sim.surface: return
	for strip in (sim.ice_ranges if sim.surface==1 else [[0,Route.LENGTH]]):
		for s in sim.track.parts:
			var a=maxf(s.left,strip[0])
			var b=minf(s.right,strip[1])
			if a>=b or world(a,0).x>1930 or world(b,0).x< -10: continue
			var edge=PackedVector2Array()
			for j in 25:
				var at=lerpf(a,b,j/24.0)
				edge.append(world(at,s.height(at)))
			var poly=edge.duplicate()
			for j in range(24,-1,-1): poly.append(edge[j]+Vector2(0,30))
			draw_colored_polygon(poly,Color("409cccce"))
			draw_polyline(edge,FROST,7,true)
			for j in range(ceili(a/65.0),ceili(b/65.0)):
				var pt=world(j*65,s.height(j*65))
				draw_line(pt+Vector2(-9,25),pt+Vector2(5,9),FROST,3,true)

func draw_crust():
	for p in sim.patches:
		var a=world(p.a,p.strip.start)
		var b=world(p.b,p.strip.start)
		if a.x>1920 or b.x<0: continue
		var mid=(a+b)*.5
		if p.gone:
			var t=sim.now-p.at
			if t<.65:
				for j in 12:
					var q=a.lerp(b,(j+.5)/12)+Vector2(0,1000*t*t+15*(j%3))
					draw_circle(q,12-j%5,Color(HOT,1-t/.65))
			continue
		var active=p.at>=0
		var ink=HOT.lerp(Color.WHITE,.35+.35*sin(sim.now*26)) if active else HOT
		draw_rect(Rect2(a,Vector2(b.x-a.x,44)),Color("782f49"))
		draw_line(a,b,ink,7)
		var n=ceili((b.x-a.x)/65)
		for j in n:
			var v=a.lerp(b,(j+.5)/n)
			draw_polyline(PackedVector2Array([v,v+Vector2(-10,14),v+Vector2(7,20),v+Vector2(-6,43)]),ink,3)
		if active:
			var left=maxf(0,p.at-sim.now)
			draw_line(a+Vector2(0,49),a.lerp(b,clampf(left/p.get("delay",sim.delay),0,1))+Vector2(0,49),ink,6)
			draw_rect(Rect2(mid+Vector2(-58,-168),Vector2(116,48)),INK)
			caption(mid.x-45,mid.y-134,"%.2f초"%left,26,ink)

func draw_vents():
	for start in sim.vents:
		var s=sim.track.parts[sim.track.index(start)]
		var a=world(start,s.height(start))
		var width=sim.vent_specs.get(start,{}).get("width",Route.WIDTH)
		if world(start+width,0).x< -280 or a.x>2100: continue
		var b=world(start+width,s.height(start+width))
		var spent=sim.used.has(start)
		var age=sim.now-sim.burst_time
		var burst=start==sim.last_vent and age<.75
		var ink=Color("736477") if spent and not burst else AMBER
		draw_line(a,b,Color("452645"),18,true)
		draw_line(a,b,ink,9,true)
		if spent and not burst: continue
		for i in 19:
			var f=fposmod(i*.618,1)
			var t=fposmod(sim.now*(2.8 if burst else 1.1)+i*.32,1)
			var height=(460*sin(PI*age/.75) if burst else 85)*t
			var p=a.lerp(b,f)+Vector2((f-.5)*height*.48,-height)
			draw_line(p,p+Vector2(0,-(40 if burst else 11)),Color(ink,(1-t)*.85),5 if burst else 3,true)
		for i in 2:
			var c=a.lerp(b,.5)+Vector2(0,-47-i*21+5*sin(sim.now*5))
			draw_polyline(PackedVector2Array([c+Vector2(-18,12),c,c+Vector2(18,12)]),ink,5,true)

func menu_draw():
	ridge(0,950,330,120,.12,Color("494267"))
	ridge(1,1060,245,82,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("06112298"))
	caption(108,85,"ODYSSEY   /   RUN 60   ·   LAVA",30,TEAL)
	caption(108,177,"귀환 경로   /   용암 상승",45)
	settings_button()
	for i in 3:
		var r=ice_button(i)
		draw_rect(r,Color("23516a") if r.has_point(get_local_mouse_position()) else INK)
		draw_rect(r,FROST,false,2)
		caption(r.position.x+24,160,["C   "+Route.CRUST[board.crust],"−","+"][i],29,FROST)
	caption(670,85,"상승 속도  %d px/s  (− / +)     최고 수위  +%d px  U / O     T  %s"%[board.rate,board.cap,["지각 변동 없음","접근 융기","탑승 융기","침하"][board.tectonic]],24,FROST)
	for i in 3:
		var r=card(i)
		var col=TINT[i]
		draw_rect(r,Color("203651") if r.has_point(get_local_mouse_position()) else Color("101e34"))
		draw_rect(r,col if board.mode==i+1 else Color("466079"),false,3)
		var a=r.position.x+34
		caption(a,303,title(i),38,col)
		caption(a,359,["기존 지형 그대로 달리기","진입 후 최고 수위까지 상승하고 유지","더 높은 곳에서 시작해 상승·하강 반복"][i],24)
		draw_line(Vector2(a,382),Vector2(a+480,382),Color("34465b"),2)
		caption(a,421,board.records[i] if board.records[i] else "처음부터 시작   →",21,col)
	caption(108,522,"구간 연습    /    "+title(board.mode-1),30,TINT[board.mode-1])
	caption(684,522,"C   균열 %.2f초  J / K     G   %s ×%.2f  (, .)     I   %s  %.1f초  [ ]"%[sim.delay,Route.VENT_MODES[board.geyser],sim.boost,Route.FLOORS[board.surface],sim.glide_seconds],23)
	for band in sim.bands:
		draw_rect(Rect2(108+1704*band[0]/Route.LENGTH,540,1704*(band[1]-band[0])/Route.LENGTH,71),Color(TINT[band[2]],.4))
	for i in ([2,5] if board.weather==2 else []):
		var a=108+1704*Route.STARTS[i]/Route.LENGTH
		var b=108+1704*Route.STARTS[i+1]/Route.LENGTH
		draw_rect(Rect2(a,540,b-a,71),Color("ffc27720"))
		caption(a+12,560,"☄",20,AMBER)
	for s in sim.track.parts:
		var path=PackedVector2Array()
		for j in 17:
			var at=lerpf(s.left,s.right,j/16.0)
			path.append(Vector2(108+1704*at/Route.LENGTH,587-s.height(at)*.078))
		draw_polyline(path,Color("85a8c9"),3,true)
		for j in 16:
			if sim.icy(lerpf(s.left,s.right,(j+.5)/16.0)): draw_line(path[j],path[j+1],FROST,6,true)
	for start in sim.vents:
		var h=sim.track.parts[sim.track.index(start)].height(start)
		var p=Vector2(108+1704*start/Route.LENGTH,587-h*.078)
		draw_circle(p,7,AMBER)
		caption(p.x-10,p.y-12,"↑",22,AMBER)
	for p in sim.patches:
		var point=Vector2(108+1704*p.a/Route.LENGTH,587-p.strip.start*.078)
		draw_line(point,point+Vector2(1704*(p.b-p.a)/Route.LENGTH,0),HOT,9)
	for p in sim.pools:
		var left=108+1704*p.a/Route.LENGTH
		var width=1704*(p.b-p.a)/Route.LENGTH
		draw_rect(Rect2(left,540,width,70),Color("ff672832"))
		draw_line(Vector2(left,601),Vector2(left+width,601),HOT,6)
	for i in 7:
		var col=TINT[board.mode-1]
		var r=slot(i)
		var x=Route.STARTS[i]
		var s=sim.track.parts[sim.track.index(x)]
		draw_circle(Vector2(108+1704*x/Route.LENGTH,587-s.height(x)*.078),8,col)
		draw_rect(r,Color("304661") if r.has_point(get_local_mouse_position()) else INK)
		draw_rect(r,col if i==board.entry else Color("3c5470"),false,2)
		caption(r.position.x+28,671,"F%d   %s"%[i+1,Route.NAMES[Route.STARTS.bsearch(x,false)-1]],24,col)
	if board.result:
		center(795,"%s    ·    %s    /    %s    ·    %.1f초    ·    운석 %d개    점프 %d회    이단 %d회"%["전체" if board.entry<0 else "F%d 연습"%(board.entry+1),board.result,Route.NAMES[sim.zone()],sim.now,sim.skyfall.total if sim.skyfall else 0,sim.counts[0],sim.counts[1]],31,TINT[board.mode-1])
	else:
		center(795,"F3   하강 평원에서 두 웅덩이를 연속으로 통과하세요.    /    점선은 최고 수위입니다.    /    #%d"%board.pattern,26,AMBER)
	var env=board.env_panel.values
	center(856,"W   바람 [ %s ]   ·   %d px/s   ·   강풍 %.1f초 / 무풍 %.1f초       M   운석 [ %s ]       Tab   유형 전환"%[Route.WINDS[env[6]],env[3],env[4],env[5],WEATHER[board.weather-1]],26,AMBER)
	center(927,"A · D  또는  ← →    이동        Space    점프 · 이단 점프        P    일시정지        Esc    종료",27)
	center(990,"1 · 2 · 3   전체 코스     /     F1 ~ F7   구간 연습     /     R   같은 패턴 재시작     /     N   새 패턴",25,TEAL)

func draw_lava():
	for p in sim.pools:
		var l=maxf(-10,world(p.a,0).x)
		var r=minf(1930,world(p.b,0).x)
		if r<=l: continue
		var top=world(0,p.level).y
		var limit=world(0,p.floor+p.get("cap",sim.lava_cap)).y
		var center_x=(l+r)*.5
		draw_dashed_line(Vector2(l,limit),Vector2(r,limit),Color("ff9769cc"),3,14)
		if top<1080:
			draw_rect(Rect2(l,top,r-l,1080-top),Color("931d2bec"))
			for j in 6:
				var h=12+j*15
				draw_rect(Rect2(l,top,r-l,h),Color("ff521a32"))
			for j in 4:
				draw_rect(Rect2(l,top-6*j,r-l,6*j+4),Color("ff7d2238"))
			draw_line(Vector2(l,top),Vector2(r,top),Color("ffac32"),10)
			draw_line(Vector2(l,top),Vector2(r,top),Color("fff39a"),4)
			for j in 56:
				var u=p.a+fposmod(j*151.27+sim.now*28,p.b-p.a)
				var xx=world(u,0).x
				var phase=fposmod(sim.now*(.5+.1*(j%4))+j*.618,1)
				if j%3==0:
					draw_circle(Vector2(xx,top-phase*85),3*(1-phase),Color(AMBER,1-phase))
				else:
					var yy=top+10+(j*17)%135
					draw_line(Vector2(xx,yy),Vector2(xx+11+14*phase,yy),Color("ffb23688"),3)
		if sim.x>=p.a and sim.x<p.b:
			draw_rect(Rect2(760,175,545,55),Color("361c29ef"))
			caption(780,213,"용암  %s    /    발과 거리 %d px"%[p.phase,ceili(sim.y-p.level)],28,AMBER)
		elif r-l>190 and top<1100:
			caption(center_x-51,limit-15,"용암  "+p.phase,22,HOT)

func draw_plates():
	for p in sim.plates:
		var kind=p.get("motion",sim.motion)
		var ink=TINT[kind-1]
		var dir=1 if kind==3 else -1
		var s=p.s
		var a=world(s.left,s.start)
		var b=world(s.right,s.end)
		if b.x<0 or a.x>1920: continue
		var w=b.x-a.x
		var dy=dir*p.get("amp",sim.amplitude)/sim.zoom_out
		var orig=world(s.left,p.base)
		var target=orig+Vector2(0,dy)
		if not p.done:
			draw_rect(Rect2(orig.x,minf(orig.y,target.y),w,absf(dy)),Color(ink,.12))
			draw_dashed_line(target,target+Vector2(w,0),ink,3,13)
		draw_rect(Rect2(a,Vector2(w,40)),Color("26364b"))
		draw_line(a,b,ink,6)
		for j in 4:
			var c=a.lerp(b,(j+.5)/4)+Vector2(0,21)
			draw_polyline(PackedVector2Array([c+Vector2(-12,-dir*5),c+Vector2(0,dir*6),c+Vector2(12,-dir*5)]),ink,4)
		if not p.done:
			var anchor=a.lerp(b,.5)+Vector2(0,-58)
			if p.at>=0: anchor.y=minf(a.y,target.y)-155
			var label=["접근","탑승","침하"][kind-1] if p.at<0 else "%.1f초"%maxf(0,p.at+p.get("seconds",sim.seconds)-sim.now)
			draw_rect(Rect2(anchor-Vector2(50,25),Vector2(100,44)),INK)
			caption(anchor.x-32,anchor.y+6,label,23,ink)

func draw_bands():
	for band in sim.bands:
		var a=world(band[0],0).x
		var b=world(band[1],0).x
		if b<0 or a>1920: continue
		var col=TINT[band[2]] if not studio else TINT[0 if sim.settings[band[2]]<sim.settings[1] else 2]
		draw_rect(Rect2(a,280,b-a,800),Color(col,.11))
		for edge in [a,b]:
			draw_dashed_line(Vector2(edge,280),Vector2(edge,1080),Color(col,.82),3,17)
		var tag=clampf((a+b)*.5,maxf(a+86,96),minf(b-86,1824))
		if b>170 and a<1750:
			draw_rect(Rect2(tag-80,280,160,52),INK)
			caption(tag-58,317,"×%.2f"%sim.settings[band[2]],30,col)

func draw_wind():
	var env=sim.settings
	var v=sim.wind_velocity()
	var text="W   무풍"
	if env[6]:
		var t=sim.wind_age()
		var sign_now=sim.wind_sign()
		if t<env[4]:
			text="W   %s   %d px/s   ·   %.1f초 후 무풍"%["순풍 →" if sign_now>0 else "역풍 ←",absf(v),env[4]-t]
		else:
			if env[6]==3: sign_now*=-1
			text="W   무풍   ·   %.1f초 후 %s"%[env[4]+env[5]-t,"순풍 →" if sign_now>0 else "역풍 ←"]
		for i in 32:
			var p=Vector2(fposmod(739*i+sim.now*sign_now*env[3]*2,2090)-85,247+(i*137)%746)
			draw_line(p,p+Vector2(v*.25,0),Color(TEAL,absf(v)*.00065),2)
	caption(48,198,text.trim_prefix("W   ") if studio else text+"     /     F9   설정",23,TEAL)

# Cut the terrain fill itself, so the background remains visible in an opening.
func ground_piece(s,l:float,r:float):
	var field=sim.get("ledge_field")
	if not field or not field.tunnels:
		super.ground_piece(s,l,r)
		return
	var cuts=[l,r]
	for row in field.tunnels:
		for at in [row.x,field.exit_x(row),row.x+row.width]:
			if at>l and at<r: cuts.append(at)
	cuts.sort()
	for i in range(1,cuts.size()):
		var a=cuts[i-1]
		var b=cuts[i]
		if b-a<.001: continue
		var row=field.tunnel((a+b)*.5)
		if not row:
			super.ground_piece(s,a,b)
			continue
		var step_count=ceili((b-a)/12.0)
		for j in step_count:
			var x0=lerpf(a,b,float(j)/step_count)
			var x1=lerpf(a,b,float(j+1)/step_count)
			var mid=(x0+x1)*.5
			var top=s.height(mid)
			if top<=row.y:
				super.ground_piece(s,x0,x1)
				continue
			var p=world(x0,s.height(x0))
			var q=world(x1,s.height(x1))
			var lift=field.jump_exit(row,mid)
			if lift or field.cutout(row,top,field.height):
				# The upper route is still walkable from above.
				if int(mid/12)%2==0: draw_line(p,q,Color(AMBER,.8),3)
				if lift and top>row.y+80 and j%12==5:
					var tip=p+Vector2.DOWN*30
					draw_polyline(PackedVector2Array([tip+Vector2(-9,9),tip,tip+Vector2(9,9)]),AMBER,3)
				continue
			var d=Vector2.DOWN*field.ROOF/sim.zoom_out
			draw_colored_polygon(PackedVector2Array([p,q,q+d,p+d]),Color("815469"))
			draw_line(p,q,Color("ffd5a5"),5)
			draw_line(p+d,q+d,TEAL,3)

func draw_ledges():
	for row in sim.ledge_field.tunnels:
		if not sim.ledge_field.side_routes.has(row.x): continue
		var tip=world(row.x+row.width-40,row.y+48)
		for i in 2:
			draw_polyline(PackedVector2Array([tip+Vector2(-10,-10),tip,tip+Vector2(-10,10)]),TEAL,4)
			tip.x-=18
	var colors=preload("res://editor/ledges.gd")
	caption(1350,106,"T   시험 운석    ·    검수 기록 제외",21,TEAL)
	for b in sim.ledge_field.blocks:
		if b.fx.has("move"):
			var x0=b.row.x+b.row.width*.5
			var rail=world(x0,b.row.y)
			var tip=world(x0+b.fx.move.dx,b.row.y+b.fx.move.dy)
			draw_line(rail,tip,Color(TEAL,.45),2)
			draw_circle(rail,5,TEAL)
			draw_circle(tip,5,TEAL)
		if b.gone: continue
		var s=b.floor
		var a=world(s.left,s.start)
		var end=world(s.right,b.bottom)
		var box=Rect2(a,end-a).intersection(Rect2(-6,-6,1932,1092))
		if end.x<0 or a.x>1920: continue
		if b.fx.has("0") or b.fx.has("1") or b.pool:
			var left=maxf(s.left,sim.view_x()-600*sim.zoom_out)
			var limit=minf(s.right,sim.view_x()+1380*sim.zoom_out)
			while left<limit:
				var right=minf(limit,left+24)
				var cap=sim.ledge_field.effect_cap(b,sim.track,(left+right)*.5)
				var floor_pt=world(right,s.start)
				for key in ["0","1"]:
					if not b.fx.has(key): continue
					var top=world(left,minf(cap,s.start+b.fx[key].height))
					var ink=Color("b798ff") if key=="0" else TEAL
					draw_rect(Rect2(top,floor_pt-top),Color(ink,.12))
					draw_dashed_line(top,Vector2(floor_pt.x,top.y),ink,2,10)
				if b.pool:
					var ceiling_pt=world(left,minf(cap,s.start+b.pool.cap))
					draw_dashed_line(ceiling_pt,Vector2(floor_pt.x,ceiling_pt.y),HOT,2,12)
					if b.pool.level>s.start:
						var top=world(left,minf(cap,b.pool.level))
						draw_rect(Rect2(top,floor_pt-top),Color("f74724bb"))
						draw_line(top,Vector2(floor_pt.x,top.y),AMBER,5)
				left=right
		if not box.has_area(): continue
		var tint=colors.ONE_WAY if b.one_way else colors.SOLID
		var flash=b.warning>0 and int(b.warning*10)%2==0
		if b.warning>0: tint=AMBER if flash else Color.WHITE
		draw_rect(box,Color(AMBER,.55) if flash else (Color(tint,0.18) if b.one_way else Color("253e60")))
		draw_rect(box,Color(tint,0.55),false,2)
		if a.y<0: continue
		var left=Vector2(box.position.x,a.y)
		var right=Vector2(box.end.x,a.y)
		draw_line(left,right,tint,5)
		if b.one_way:
			draw_dashed_line(left+Vector2.DOWN*7,right+Vector2.DOWN*7,tint,2,12)
		if is_same(sim.support,s): draw_line(left,right,Color.WHITE,2)
		var label=colors.Effects.label(b.row)
		if b.warning>0: label+=" %.1f초"%b.warning
		if b.fx.has("4") and b.touch>=0: label+=" %.1f초"%maxf(0,b.touch+b.fx["4"].v-sim.now)
		if b.fx.has("3") and b.vented: label+=" 사용됨"
		if b.fx.has("2"): draw_line(left+Vector2.DOWN*5,right+Vector2.DOWN*5,Color("82eaff"),4)
		if label:
			var px=clampf(left.x,0,1650)
			draw_rect(Rect2(px,a.y+6,minf(460,label.length()*19+16),31),Color("081322ca"))
			caption(px+6,a.y+28,label,18,Color.WHITE)

func terrain():
	super.terrain()
	if studio:
		draw_bands()
		draw_ice()
		draw_plates()
		if sim.get("ledge_field"): draw_ledges()
		draw_crust()
		draw_vents()
		draw_lava()
		draw_wind()
		if sim.get("danger"): sim.danger.paint(self,sim)
		caption(48,148,"중력  ×%.2f"%sim.settings[sim.gravity_slot],23,TEAL)

func _draw():
	if studio:
		super._draw()
		if sim.get("sliding")!=null:
			var state="공중" if sim.air else "슬라이딩" if sim.sliding else "가속 유지 %.2f초"%sim.boost_left if sim.boost_left>0 else "주행" if absf(sim.vx)>.01 else "정지"
			caption(48,105,"%s    /    %d px/s    ×%.2f"%[state,roundi(absf(sim.vx)),absf(sim.vx)/sim.speed],23,AMBER)
		return
	if not sim: return
	if board.menu:
		menu_draw()
		return
	terrain()
	draw_bands()
	draw_ice()
	draw_plates()
	draw_crust()
	draw_vents()
	draw_lava()
	if sim.skyfall:
		SkyView.paint(self,sim,false)
		if sim.skyfall.active or sim.skyfall.due:
			center(135,"%d차    /    운석 %d개    %s"%[sim.skyfall.pin_cursor,sim.skyfall.burst_size,("시차" if sim.skyfall.stagger else "동시") if board.weather==3 and sim.skyfall.burst_size>1 else ""],27,TINT[mini(2,sim.skyfall.burst_size-1)])
		var count=sim.skyfall.pin_cursor
		var status="%d / 5회"%count if board.weather==2 else "%d회"%count
		caption(1440,110,"패턴 %04d    ·    %s    ·    %d개"%[sim.pattern,status,sim.skyfall.total],22,TEAL)
		for b in sim.skyfall.active:
			var t=b.stop-b.at
			var hit=world(b.x+b.vx*t,b.y+b.vy*t-b.r)
			var ink=TINT[(int(b.id.right(1))-1)%3]
			draw_line(hit-Vector2(22,0),hit+Vector2(22,0),ink,5,true)
			draw_dashed_line(hit,world(b.x+b.vx*(sim.now-b.at),b.y+b.vy*(sim.now-b.at)),Color(ink,.68),2,12)
	particles()
	draw_wind()
	caption(48,240,"%s   %d px/s  − / +    ·    최고 +%d px  U / O    ·    T  %s"%[Route.LABELS[board.mode-1],board.rate,board.cap,["변동 없음","접근 융기","탑승 융기","침하"][board.tectonic]],21,TINT[board.mode-1])
	var tint=TINT[sim.gravity_slot]
	caption(48,70,"%s    /    %02d   %s"%["중력 ×%.2f"%sim.settings[sim.gravity_slot],sim.zone()+1,Route.NAMES[sim.zone()]],32,tint)
	caption(48,113,"M    "+WEATHER[board.weather-1]+"      /      Tab    유형 전환",22,tint)
	if sim.last_jump: caption(48,155,sim.last_jump,23)
	var progress=sim.x/sim.finish_x
	draw_rect(Rect2(652,48,580,12),Color("45536a"))
	draw_rect(Rect2(652,48,580*progress,12),tint)
	caption(1250,67,"%d%%"%floori(progress*100),26)
	caption(1440,67,"%.1f초    /    남은 거리  %d px"%[sim.now,ceili(sim.finish_x-sim.x)],26)
	var goal=world(sim.finish_x,0).x
	if goal<1920:
		draw_dashed_line(Vector2(goal,180),Vector2(goal,1080),TEAL,5,14)
		caption(goal-28,160,"도착",26,TEAL)
	if sim.air: icons_at(runner.position)
	if board.paused:
		draw_rect(Rect2(0,0,1920,1080),Color("071328aa"))
		settings_button()
		center(484,"일시정지",55)
		center(568,"P   계속하기     /     R   재시작     /     Esc   코스 선택",29,TEAL)
	elif sim.clock.elapsed<0:
		center(400,title(board.mode-1)+"     ·     Tab  유형 전환",41,tint)
		center(495,str(ceili(-sim.clock.elapsed/1e6)),130)
		center(575,"A · D  또는  ← →   이동      Space   점프 · 이단 점프      Esc   코스 선택",28)
