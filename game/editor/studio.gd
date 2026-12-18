extends "res://editor/objects.gd"
const A=Color("58ead4")
const W=Color("eff6ff")
const S=Color("9baec9")
const O=Color("ffc074")
const B=Color("121f34")
const EDGE=Color("2b425e")
const MAP=Rect2(48,245,1360,535)
const MINI=Rect2(48,846,1360,80)
var font=SystemFont.new()
var settings={"show_fps":false}
var buttons=[]
var browser=false
var page=0
var playing
var tick=0
var freeze=0
var full=false
var exporting=false
var overview=false
var confirm=false
var pending=0
var isolated=false

func _ready():
	Engine.max_fps=60
	font.font_names=["Malgun Gothic","Arial"]
	cfg.enable_shooting()
	cfg.restore()
	shapes=read("res://data/obstacles.json").types
	open_data(template(2,7,false))
	if "--studio-probe" in OS.get_cmdline_user_args():
		for mode in 3:
			for n in range(1,9 if mode==0 else 13):
				for fast in [false,true]:
					open_data(template(mode,n,fast))
					list_objects()
					props()
		print("STUDIO LOADED 64")
		get_tree().quit()

func txt(x,y,value,size=24,color=W,width=-1):
	draw_string(font,Vector2(x,y),str(value),HORIZONTAL_ALIGNMENT_LEFT,width,size,color)

func box(rect,color,edge=EDGE):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	draw_style_box(style,rect)

func btn(x,y,w,title,action,on=false):
	var rect=Rect2(x,y,w,52)
	box(rect,A if on else B,A if on else EDGE)
	draw_string(font,Vector2(x,y+35),title,HORIZONTAL_ALIGNMENT_CENTER,w,23,B if on else W)
	buttons.append([rect,action])

func world(x:float,y:float,rect,all):
	var frac=x/total if all else x/span-section
	if d.mode==0: y=high+low-y
	return rect.position+rect.size*Vector2(frac,float(y-low)/(high-low))

func point(pos):
	var uv=(pos-MAP.position)/MAP.size
	return Vector2((section+uv.x)*span,lerpf(low,high,uv.y))

func lines(points,color,rect,width):
	var prev=null
	for p in points:
		var next=world(p.x,p.y,rect,rect==MINI or overview)
		if prev!=null and next.x>=rect.position.x and prev.x<=rect.end.x:
			draw_line(prev.clamp(rect.position,rect.end),next.clamp(rect.position,rect.end),color,width,true)
		prev=next

func paint(rect,all):
	draw_rect(rect,Color("081322"))
	var mini=rect==MINI
	var n=ceili(d.duration/5.0) if all else 5
	for i in n:
		var x=rect.position.x+i*rect.size.x/n
		draw_line(Vector2(x,rect.position.y),Vector2(x,rect.end.y),EDGE,1)
		if not mini: txt(x+6,rect.position.y+25,("%02d"%(i+1)) if all else ("%d s"%(section*5+i)),19,S)
	for i in range(1,6):
		var y=rect.position.y+rect.size.y*i/6
		draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("192b44"),1)
	if d.mode==0:
		for o in model.obstacles.items:
			var pts=[]
			for v in o.points: pts.append(Vector2(o.x+v.x,o.y+v.y))
			lines(pts,Color("ec7965"),rect,4)
		for s in model.track.parts:
			var pts=[]
			for j in 13:
				var x=lerpf(s.left,s.right,j/12.0)
				pts.append(Vector2(x,s.height(x)))
			lines(pts,O,rect,2 if mini else 5)
	else:
		for p in model.field.pieces:
			var a=world(p.box.position.x,p.box.position.y,rect,all)
			var b=world(p.box.end.x,p.box.end.y,rect,all)
			if a.x>=rect.end.x or b.x<=rect.position.x: continue
			var color=Color("ed806c") if p.get("red",false) else Color("57759c")
			if mini:
				draw_rect(Rect2(a,Vector2(maxf(2,b.x-a.x),maxf(3,b.y-a.y))).intersection(rect),color)
			else:
				var poly=PackedVector2Array()
				for v in p.poly: poly.append(world(v.x,v.y,rect,all).clamp(rect.position,rect.end))
				if Geometry2D.triangulate_polygon(poly).size()>0: draw_colored_polygon(poly,color)
	for m in markers:
		var at=world(m[2],m[3],rect,all)
		if not rect.has_point(at): continue
		var color=Color("f690ef") if m[4]=="적" else O if m[4]=="암석" else W
		if mini and d.mode!=0 and m[4]!="적": continue
		draw_circle(at,3 if mini else 10,color)
		if not mini:
			if m[4]=="적": txt(at.x-23,at.y-18,["M","H","T"][int(m[0][m[1]].kind)] if d.get("enemy")=="machine" else "P",21,color)
			if is_same(m[0][m[1]],selected): draw_arc(at,20,0,TAU,36,A,4,true)
	lines(trace,A,rect,2 if mini else 3)
	if mini and not overview:
		draw_rect(Rect2(rect.position+Vector2(section*rect.size.x/n,0),Vector2(rect.size.x/n,rect.size.y)),A,false,3)
	draw_rect(rect,EDGE,false,2)

func _draw():
	buttons=[]
	if playing: return
	draw_rect(Rect2(0,0,1920,1080),Color("091222"))
	list_objects()
	props()
	txt(48,62,"ODYSSEY    /    STAGE STUDIO",30,A)
	txt(522,60,d.id+"    ·    "+("고속" if d.fast_speed else "일반")+"    /    "+str(int(d.duration))+" s"+("  *" if dirty else ""),26)
	for i in 5: btn(1044+i*169,22,156,["불러오기","새 작업","복제","저장","PNG 출력"][i],["open","new","copy","save","png"][i],i==3)
	for i in tools.size(): btn(48+i*168,112,156,tools[i],"tool"+str(i),tool==i)
	btn(1028,112,176,"실행 취소","undo")
	btn(1220,112,188,"선택 삭제","delete")
	txt(48,218,"전체 지도" if overview else "구간  %02d / %02d       %d – %d초"%[section+1,ceili(d.duration/5.0),section*5,section*5+5],29,W)
	txt(676,217,"흰색  배치점      주황  지형·암석      보라  적      민트  검사 경로",21,S)
	paint(MAP,overview)
	txt(48,825,"전체 구간    /    클릭으로 이동   ·   휠로 앞뒤 이동",22,S)
	paint(MINI,true)
	box(Rect2(1440,110,432,816),B)
	txt(1470,162,"속성   /   "+(current()[4] if current() else "스테이지"),28,A)
	for i in params.size():
		var p=params[i]
		var v=p[1].get(p[2],p[6] if p.size()==7 else 0) if p[1] is Dictionary else p[1][p[2]]
		if p[0]=="파괴": v="가능" if v.begins_with("R") else "불가"
		elif p[0]=="유형": v=["미사일","수평","타겟"][int(v)]
		elif v is float: v=snappedf(v,0.01)
		var y=191+i*65
		txt(1468,y+34,p[0],22,S)
		btn(1620,y,47,"−","minus"+str(i))
		draw_string(font,Vector2(1669,y+34),str(v),HORIZONTAL_ALIGNMENT_CENTER,122,22,W)
		btn(1795,y,48,"+","plus"+str(i))
	if selected and current()[4]=="적": txt(1468,613,"수량은 선택한 배치점 기준",21,S)
	elif not selected and d.mode==2 and layout.has("waves"): txt(1468,613,"기본 적 배치    %d개"%model.hunt.waves.size(),21,S)
	txt(1470,693,"검수    /    "+status[int(d.review)],24,O)
	btn(1468,718,174,"제작 완료","finish")
	btn(1656,718,188,"전체 검증","audit")
	btn(1468,785,174,"구간 시험","part")
	btn(1656,785,188,"처음부터","play",true)
	btn(1468,851,376,"승인본 저장" if not confirm else "승인본 교체 확인","approve")
	txt(48,984,note,24,A,1810)
	txt(48,1040,"빈 곳 클릭   선택 해제      /      ← →   구간 이동      /      F5   시험      /      Space   점프·상승      /      Esc   편집 복귀",22,S)
	if browser: library_draw()

func library_draw():
	buttons=[]
	draw_rect(Rect2(0,0,1920,1080),Color("030817e8"))
	box(Rect2(210,90,1500,906),B)
	txt(264,162,"스테이지 불러오기    /    원본은 작업용 사본으로 열립니다",32,A)
	for i in 3:
		txt(266,231+i*145,Modes[i],23,O)
		for j in (8 if i==0 else 12):
			for k in 2:
				btn(427+j*102,190+i*145+k*58,95,"%02d %s"%[j+1,"일반" if k==0 else "고속"],"load%d"%[i*100+j*2+k])
	txt(266,668,"저장된 작업본 및 승인본     "+str(page+1)+" / "+str(maxi(1,ceili(library.size()/6.0))),25,A)
	for i in mini(6,library.size()-page*6):
		var path=library[i+page*6]
		btn(266+i%2*687,698+floori(i/2.0)*62,670,("승인    " if path.begins_with("approved") else "작업    ")+path.get_file().get_basename(),"file"+str(i+page*6))
	btn(266,910,173,"이전","prev")
	btn(455,910,173,"다음","next")
	btn(1430,910,210,"닫기","close")

func act(cmd):
	if cmd!="approve": confirm=false
	drag=false
	if cmd.begins_with("tool"):
		tool=int(cmd.substr(4))
		selected=null
		if tools[tool]=="별똥별":
			tool=0
			if not d.has("weather"):
				remember()
				d.weather=read("res://data/meteors.json").rules
				d.caps={"normal":1,"path":0,"target":0}
				rebuild()
			note="별똥별   ·   전체 상한 0은 제한 없음   /   세 유형을 모두 0으로 설정하면 꺼집니다"
	elif cmd.begins_with("minus") or cmd.begins_with("plus"):
		adjust(params[int(cmd.right(1))],-1 if cmd.begins_with("minus") else 1)
	elif cmd.begins_with("load"):
		var n=int(cmd.substr(4))
		open_data(template(floori(n/100.0),1+floori((n%100)/2.0),n%2==1))
		browser=false
	elif cmd.begins_with("file"):
		var path=library[int(cmd.substr(4))]
		var obj=read(ROOT+path)
		if obj is Dictionary:
			open_data(obj)
			if path.begins_with("approved"): new_id()
			browser=false
	else:
		match cmd:
			"open":
				if edited and not save(): return
				library=[]
				for folder in ["drafts","approved"]:
					if not DirAccess.dir_exists_absolute(ROOT+folder): continue
					for file in DirAccess.get_files_at(ROOT+folder):
						if file.ends_with(".json"): library.append(folder+"/"+file)
				library.sort_custom(func(a,b):return FileAccess.get_modified_time(ROOT+a)>FileAccess.get_modified_time(ROOT+b))
				page=0
				browser=true
			"prev": page=maxi(0,page-1)
			"next":
				if (page+1)*6<library.size(): page+=1
			"close": browser=false
			"save": save()
			"new","copy":
				if edited and not save(): return
				open_data(d.duplicate(true))
				new_id()
				if cmd=="new":
					if d.mode==0:
						d.strips=[[100000,0,0,0,0]]
						d.items.clear()
						d.groups.clear()
						d.erase("weather")
					elif layout is Array:
						layout.clear()
						if d.kind=="canyon": layout.append_array([[-640,184,896,0],[2000,184,896,0]])
					else:
						layout.rocks.clear()
						layout.forks.clear()
						if layout.has("waves"): layout.waves.clear()
				rebuild()
				edited=true
				note="새 작업본   ·   "+d.uid
			"undo":
				if undo:
					var history=undo.duplicate()
					var prev=history.pop_back()
					var pos=section
					open_data(prev)
					edited=true
					undo=history
					section=pos
					d.review=0
					dirty=true
					rebuild()
			"delete": remove_item()
			"finish":
				d.review=maxi(1,d.review)
				dirty=true
				save()
			"audit":
				if d.review==0: note="제작 완료를 먼저 누르세요"
				else:
					note="현재 구간과 인접 구간을 포함한 전체 경로 검증 중…"
					audit()
			"approve":
				if d.review<3: note="제작 완료 → 전체 검증 → 처음부터 직접 완주 후 승인할 수 있습니다"
				elif not confirm:
					confirm=true
					note="현재 작업본을 사용 승인하려면 한 번 더 클릭하세요"
				else:
					confirm=false
					d.review=4
					if save_copy("approved"):
						dirty=true
						if save(): note="승인본을 별도로 보관했습니다"
					else: d.review=3; note="승인본 저장 실패"
			"play","part": launch(cmd=="play")
			"png": export_maps()
	queue_redraw()

func export_maps():
	var path=ROOT+"maps/"+d.uid+"/"
	if DirAccess.make_dir_recursive_absolute(path)!=OK: note="출력 폴더 오류"; return
	exporting=true
	var pos=section
	selected=null
	var ok=true
	for i in range(-1,ceili(d.duration/5.0)):
		overview=i<0
		section=maxi(i,0)
		note="전체 지도   ·   "+d.uid if overview else "구간 %02d   ·   "%(section+1)+d.uid
		queue_redraw()
		await RenderingServer.frame_post_draw
		var img=get_viewport().get_texture().get_image()
		if img.save_png(path+("00_full" if overview else "%02d"%(i+1))+".png")!=OK: ok=false
	section=pos
	overview=false
	exporting=false
	note="PNG 저장 완료   ·   "+ProjectSettings.globalize_path(path) if ok else "PNG 저장 실패"
	if ok and OS.get_environment("FLIGHT_SHOTS")=="": OS.shell_open(ProjectSettings.globalize_path(path))
	queue_redraw()

# A local trial can start even when the earlier route is impassable.
# Do not carry kills, shots or earlier enemies into this isolated preview.
func local_start():
	isolated=true
	model=make_model()
	var t=section*5.0
	if d.mode==0:
		model.x=section*span
		model.part=model.track.index(model.x)
		var strip=model.track.parts[model.part]
		model.x=minf(model.x,strip.right-0.1)
		model.y=strip.height(model.x)
		model.camera.base=model.y
		model.clock.elapsed=roundi(t*1e6)
		model.now=t
		if model.skyfall: model.skyfall.next_cycle=t+model.skyfall.cfg.period
	else:
		model.t=t
		var pos=section*span
		var gap=INF
		for lane in model.field.lanes:
			if lane.has("mid") and absf(lane.x-pos)<gap:
				gap=absf(lane.x-pos)
				model.y=lane.mid
		if model.field.canyon:
			for i in range(1,layout.size()):
				var a=layout[i-1]
				var b=layout[i]
				if b[0]>=pos and b[0]>a[0]:
					model.y=lerpf((a[1]+a[2])/2,(b[1]+b[2])/2,(pos-a[0])/(b[0]-a[0]))
					break
		model.initial_y=model.y
		model.safety=t
		if model.hunt:
			while model.hunt.cursor<model.hunt.waves.size() and model.hunt.waves[model.hunt.cursor].at<t: model.hunt.cursor+=1
	tick=section*300

func launch(from_start):
	isolated=false
	full=from_start
	model=make_model()
	tick=0
	pending=0
	freeze=0
	if not full and section>0:
		if not check_path:
			if d.mode==0:
				run_path()
			else: check_path=Planner.plan(runtime,cfg.values,d.fast_speed,1)
		var idx=0
		while (model.x<section*span if d.mode==0 else tick<section*300):
			if ended():
				local_start()
				break
			if idx<check_path.size() and check_path[idx]==tick:
				model.press()
				idx+=1
			advance()
		freeze=90
	if d.mode==0:
		playing=preload("res://modes/run/lab.gd").new()
		playing.sim=model
		playing.stage=d.index-1
		playing.fast=d.fast_speed
		add_child(playing)
		playing.refresh()
	else:
		playing=preload("res://modes/flappy/display.gd").new()
		playing.m=model
		playing.stage=runtime
		playing.shooting=d.mode==2
		playing.fast=d.fast_speed
		playing.tuning=cfg
		playing.mode="play"
		playing.count=3
		add_child(playing)
		playing.setup_art()
		freeze=180 if full or not section else 90
	queue_redraw()

func ended():
	return model.clock.paused or not model.clock.result.is_empty() if d.mode==0 else model.outcome!=""

func advance():
	if d.mode==0: model.step()
	else: model.advance(1.0/60)
	tick+=1

func back():
	var success=model.clock.result.get("success",false) if d.mode==0 else model.outcome=="success"
	var at=model.now if d.mode==0 else model.t
	note=("독립 구간 · 앞 구간 상태 제외   /   " if isolated else "")+("완주" if success else "시험 종료")+"   ·   %.2f초"%at
	if success and full and d.review==2:
		d.review=3
		dirty=true
		if save(): note="직접 완주 기록 완료   ·   승인 가능"
	playing.queue_free()
	playing=null
	rebuild()

func _physics_process(_delta):
	if not playing: return
	if freeze>0:
		freeze-=1
		if d.mode!=0:
			playing.count=ceili(freeze/60.0)
			playing.queue_redraw()
		return
	while pending>0:
		model.press()
		pending-=1
	advance()
	if ended(): back(); return
	if d.mode==0: playing.refresh()
	else: playing.queue_redraw()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and edited and not d.is_empty(): save()

func _input(e):
	if exporting: return
	if e is InputEventKey and e.pressed and not e.echo:
		if playing:
			if e.keycode==KEY_ESCAPE: back()
			elif e.keycode==KEY_SPACE and freeze==0: pending+=1
			return
		if browser:
			if e.keycode==KEY_ESCAPE: act("close")
			return
		match e.keycode:
			KEY_LEFT,KEY_RIGHT: section=clampi(section+(1 if e.keycode==KEY_RIGHT else -1),0,ceili(d.duration/5.0)-1)
			KEY_DELETE: act("delete")
			KEY_F5: act("play")
			KEY_S: if e.ctrl_pressed: act("save")
			KEY_Z: if e.ctrl_pressed: act("undo")
			KEY_ESCAPE: tool=0; selected=null
		queue_redraw()
	if playing: return
	if e is InputEventMouseMotion and drag and MAP.has_point(e.position):
		if anchor!=null:
			if anchor.distance_to(e.position)<4: return
			remember()
			anchor=null
		var p=point(e.position)
		move_to(p.x,p.y)
	if not e is InputEventMouseButton: return
	if not e.pressed:
		drag=false
		return
	if e.button_index==MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b[0].has_point(e.position): act(b[1]); return
	if browser: return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		section=clampi(section+(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,ceili(d.duration/5.0)-1)
	elif MINI.has_point(e.position):
		section=floori((e.position.x-MINI.position.x)/MINI.size.x*ceili(d.duration/5.0))
	elif MAP.has_point(e.position):
		var p=point(e.position)
		selected=null
		if tool and e.button_index==MOUSE_BUTTON_LEFT: add_at(p.x,p.y)
		else:
			var best=28.0
			for m in markers:
				var dist=world(m[2],m[3],MAP,false).distance_to(e.position)
				if dist<best:
					best=dist
					selected=m[0][m[1]]
			if selected:
				if e.button_index==MOUSE_BUTTON_RIGHT: remove_item()
				else: anchor=e.position; drag=true
	queue_redraw()
