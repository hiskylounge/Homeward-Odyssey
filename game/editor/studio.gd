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
var tab=0
var rows=[]
var sort_id=0
var search:LineEdit
var name_box:LineEdit
var dialog=""
var target=""
var message=""
var playing
var tick=0
var freeze=0
var full=false
var exporting=false
var overview=false
var confirm=false
var pending=0
var isolated=false
const RUN_MAP=Rect2(48,245,1360,425)
const RUN_MINI=Rect2(48,733,1360,193)
var numeric=[]
var invalid=false

var bend_x=0.0

func open_data(data,folder=""):
	view_section=-1
	super.open_data(data,folder)

func main_rect():
	return RUN_MAP if d.mode==0 else MAP

func mini_rect():
	return RUN_MINI if d.mode==0 else MINI

func change_height(offset,scale):
	var middle=(view_top+view_bottom)*0.5+offset*(view_top-view_bottom)
	var radius=clampf((view_top-view_bottom)*scale/2,150,150000)
	view_top=middle+radius
	view_bottom=middle-radius
	queue_redraw()


func _ready():
	Engine.max_fps=60
	font.font_names=["Malgun Gothic","Arial"]
	search=input_box()
	search.position=Vector2(472,305)
	search.size=Vector2(530,52)
	search.placeholder_text="이름 또는 번호 검색"
	search.text_changed.connect(func(_s):filter_rows())
	name_box=input_box()
	name_box.position=Vector2(545,463)
	name_box.size=Vector2(826,72)
	name_box.text_changed.connect(func(_v):
		if dialog=="numeric" and invalid:
			invalid=false
			queue_redraw())
	name_box.text_submitted.connect(func(_s):apply_dialog())
	cfg.enable_shooting()
	cfg.restore()
	shapes=read("res://data/obstacles.json").types
	open_data(template(2,7,false))
	if Catalog.import_old()>0: note="일부 이전 파일을 가져오지 못했습니다. 기존 파일은 그대로 있습니다."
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

const EnemyArt=preload("res://modes/shooting/visuals.gd")
const TYPE_COLORS=[Color("ffad62"),Color("59d9ff"),Color("ec88ff"),Color("ff747d")]

func enemy_icon(at,kind,radius):
	match int(kind):
		0: EnemyArt.turret(self,at,radius,0,0)
		3: EnemyArt.hunter(self,at,radius,0,0,0)
		_: EnemyArt.drone(self,at,radius,int(kind))

func btn(x,y,w,title,action,on=false):
	var rect=Rect2(x,y,w,52)
	box(rect,A if on else B,A if on else EDGE)
	var inset=0
	if title in ENEMIES:
		inset=34
		enemy_icon(Vector2(x+21,y+26),ENEMIES.find(title),16)
	draw_string(font,Vector2(x+inset,y+35),title,HORIZONTAL_ALIGNMENT_CENTER,w-inset,23,B if on else W)
	buttons.append([rect,action])

func world(x:float,y:float,rect,all):
	var frac=x/total if all else x/span-section
	if d.mode==0:
		var top=high if all else view_top
		var bottom=low if all else view_bottom
		return rect.position+rect.size*Vector2(frac,(top-y)/(top-bottom))
	return rect.position+rect.size*Vector2(frac,float(y-low)/(high-low))

func point(pos):
	var rect=main_rect()
	var uv=(pos-rect.position)/rect.size
	if d.mode==0: return Vector2((section+uv.x)*span,lerpf(view_top,view_bottom,uv.y))
	return Vector2((section+uv.x)*span,lerpf(low,high,uv.y))

func lines(points,color,rect,width):
	var prev=null
	for p in points:
		var next=world(p.x,p.y,rect,rect==mini_rect() or overview)
		if prev!=null and next.x>=rect.position.x and prev.x<=rect.end.x:
			var delta=next-prev
			var start=0.0
			var stop=1.0
			for axis in 2:
				if is_zero_approx(delta[axis]):
					if prev[axis]<rect.position[axis] or prev[axis]>rect.end[axis]: stop=-1
					continue
				var u=(rect.position[axis]-prev[axis])/delta[axis]
				var v=(rect.end[axis]-prev[axis])/delta[axis]
				start=maxf(start,minf(u,v))
				stop=minf(stop,maxf(u,v))
			if stop>start: draw_line(prev+delta*start,prev+delta*stop,color,width,true)
		prev=next

func paint(rect,all):
	draw_rect(rect,Color("081322"))
	var mini=rect==mini_rect()
	var n=ceili(d.duration/5.0) if all else 5
	for i in n:
		var x=rect.position.x+i*rect.size.x/n
		draw_line(Vector2(x,rect.position.y),Vector2(x,rect.end.y),EDGE,1)
		if not mini: txt(x+6,rect.position.y+25,("%02d"%(i+1)) if all else ("%d s"%(section*5+i)),19,S)
	for i in range(1,6):
		var y=rect.position.y+rect.size.y*i/6
		draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("192b44"),1)
	if d.mode==0:
		if not all:
			for i in range(1,6):
				var value=lerpf(view_top,view_bottom,i/6.0)
				txt(rect.position.x+8,rect.position.y+rect.size.y*i/6-6,"%+d"%roundi(value),18,S)
			if view_bottom<0 and view_top>0:
				var y0=world(section*span,0,rect,false).y
				draw_dashed_line(Vector2(rect.position.x,y0),Vector2(rect.end.x,y0),Color("568c9c"),2,9)
		for o in model.obstacles.items:
			var pts=[]
			for v in o.points: pts.append(Vector2(o.x+v.x,o.y+v.y))
			lines(pts,Color("ec7965"),rect,4)
		for s in model.track.parts:
			var pts=[]
			var left=maxf(s.left,0 if all else section*span)
			var right=minf(s.right,total if all else (section+1)*span)
			if right<=left: continue
			for j in 25:
				var x=lerpf(left,right,j/24.0)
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
		var kind=int(m[0][m[1]].kind) if m[4]=="적" else -1
		var color=TYPE_COLORS[kind] if kind>=0 else O if m[4]=="암석" else W
		if mini and d.mode!=0 and m[4]!="적": continue
		draw_circle(at,3 if mini else 10,color)
		if not mini:
			if kind>=0:
				enemy_icon(at,kind,16)
				txt(clampf(at.x-26,rect.position.x,rect.end.x-66),maxf(rect.position.y+23,at.y-23),ENEMIES[kind],20,color)
			if is_same(m[0][m[1]],selected): draw_arc(at,20,0,TAU,36,A,4,true)
	if not exporting and d.mode==0 and tools[tool]=="도약 보기" and jump_arc:
		var sky=Color("76caff")
		lines(jump_arc,sky,rect,3 if mini else 5)
		for v in [jump_arc.front(),jump_arc.back()]:
			var screen=world(v.x,v.y,rect,all)
			if rect.has_point(screen): draw_circle(screen,4 if mini else 9,sky)
	else: lines(trace,A,rect,2 if mini else 3)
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
	txt(490,47,(group.get_file() if group!="" else d.id+"  /  "+proposed),22,W,525)
	txt(490,77,("고속" if d.fast_speed else "일반")+"   ·   %d초"%d.duration+("   ·   미저장" if dirty else ""),19,S)
	btn(882,112,136,"이름 변경","name")
	for i in 5: btn(1044+i*169,22,156,["목록 / 열기","새 작업","복제","저장","PNG 출력"][i],["open","new","copy","save","png"][i],i==3)
	var stride=119 if tools.size()==7 else 168
	for i in tools.size(): btn(48+i*stride,112,stride-10,tools[i],"tool"+str(i),tool==i)
	btn(1028,112,176,"실행 취소","undo")
	btn(1220,112,188,"선택 삭제","delete")
	txt(48,218,"전체 지도" if overview else "구간  %02d / %02d       %d – %d초"%[section+1,ceili(d.duration/5.0),section*5,section*5+5],29,W)
	if d.mode==0:
		txt(538,217,"높이  %d ~ %d"%[view_bottom,view_top],21,S)
		for i in 5: btn(866+i*109,180,101,["↑","↓","확대","축소","맞춤"][i],"view"+str(i))
		txt(48,712,"전체 고도   /   클릭으로 구간 이동     ·     Shift + 휠  위아래 이동     ·     Ctrl + 휠  높이 확대·축소",22,S)
	else:
		txt(676,217,"적 아이콘  등장 시점과 높이      주황  암석      민트  검사 경로" if d.mode==2 else "흰색  배치점      주황  지형·암석      민트  검사 경로",21,S)
		txt(48,825,"전체 구간    /    클릭으로 이동   ·   휠로 앞뒤 이동",22,S)
	paint(main_rect(),overview)
	paint(mini_rect(),true)
	if d.mode==0 and tools[tool]=="높이 찍기" and not browser and dialog=="" and not exporting:
		var mouse=get_local_mouse_position()
		if RUN_MAP.has_point(mouse):
			var p=point(mouse)
			draw_dashed_line(Vector2(RUN_MAP.position.x,mouse.y),Vector2(RUN_MAP.end.x,mouse.y),Color("58ead488"),2,8)
			var tag=Rect2(clampf(mouse.x+12,48,1148),clampf(mouse.y-55,246,618),258,47)
			box(tag,B)
			txt(tag.position.x+12,tag.position.y+32,"X %d    높이 %d"%[roundi(p.x),roundi(p.y)],20,A)
	box(Rect2(1440,110,432,816),B)
	txt(1470,162,"속성   /   "+(current()[4] if current() else "스테이지"),28,A)
	for i in params.size():
		var p=params[i]
		var v=p[1].get(p[2],p[6] if p.size()==7 else 0) if p[1] is Dictionary else p[1][p[2]]
		if p[0]=="파괴": v="가능" if v.begins_with("R") else "불가"
		elif p[0]=="유형": v=ENEMIES[int(v)]
		elif v is float: v=snappedf(v,0.01)
		var y=191+i*65
		txt(1468,y+34,p[0],22,S)
		btn(1620,y,47,"−","minus"+str(i))
		if p.size()>=6:
			var cell=Rect2(1671,y,120,52)
			box(cell,Color("091827"),Color("346475"))
			buttons.append([cell,"value"+str(i)])
		draw_string(font,Vector2(1669,y+34),str(v),HORIZONTAL_ALIGNMENT_CENTER,122,22,A if p.size()>=6 else W)
		btn(1795,y,48,"+","plus"+str(i))
	if selected and current()[4]=="지형":
		if current()[1]>0: btn(1468,584,375,"모서리 둥글게","round")
		txt(1468,574,"점 높이  %d   ·   속성은 오른쪽 지형"%roundi(current()[3]),20,S)
	elif selected and current()[4]=="적": txt(1468,613,"수량은 선택한 배치점 기준",21,S)
	elif not selected and d.mode==2 and layout.has("waves"): txt(1468,613,"기본 적 배치    %d개"%model.hunt.waves.size(),21,S)
	txt(1468,650,"민트색 숫자 클릭   ·   직접 입력",20,S)
	txt(1470,693,"검수    /    "+status[int(d.review)],24,O)
	btn(1468,718,174,"제작 완료","finish")
	btn(1656,718,188,"전체 검증","audit")
	btn(1468,785,174,"구간 시험","part")
	btn(1656,785,188,"처음부터","play",true)
	btn(1468,851,376,"승인본 저장" if not confirm else "승인본 교체 확인","approve")
	txt(48,984,note,24,A,1810)
	txt(48,1040,"빈 곳 클릭   선택 해제      /      ← →   구간 이동      /      F5   시험      /      Space   점프·상승      /      Esc   편집 복귀",22,S)
	if browser: library_draw()

	if dialog!="": draw_dialog()

func input_box():
	var field=LineEdit.new()
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",25)
	field.max_length=28
	field.clear_button_enabled=true
	field.hide()
	add_child(field)
	return field

func refresh_library():
	rows=Catalog.entries(tab)
	filter_rows()

func filter_rows():
	var query=search.text.strip_edges().to_lower()
	library=rows.duplicate() if query.is_empty() else rows.filter(func(row):return row.folder.get_file().to_lower().contains(query))
	library.sort_custom(func(a,b):
		if sort_id==1 and a.name!=b.name: return a.name.naturalnocasecmp_to(b.name)<0
		if sort_id==2 and a.date!=b.date: return a.date>b.date
		return a.number<b.number)
	page=0
	queue_redraw()

func library_draw():
	buttons=[]
	draw_rect(Rect2(0,0,1920,1080),Color("030817f8"))
	box(Rect2(72,38,1776,1004),B)
	txt(116,111,"스테이지 관리",38,A)
	for i in 3: btn(478+i*200,70,190,Modes[i],"tab"+str(i),tab==i)
	btn(1280,70,285,"저장 폴더 열기","root")
	btn(1585,70,208,"닫기","close")
	txt(116,193,"원본",25,O)
	for k in 2:
		txt(212,193+k*61,"고속" if k else "일반",22,S)
		for j in (8 if tab==0 else 12):
			btn(311+j*124,158+k*61,111,"%02d"%(j+1),"load%d"%(tab*100+j*2+k))
	txt(116,341,"내 스테이지   ·   %d개"%library.size(),28,A)
	btn(1030,304,282,"정렬   /   "+["번호순","이름순","최근 저장순"][sort_id],"sort")
	btn(1352,304,105,"이전","prev")
	txt(1490,340,"%d / %d"%[page+1,maxi(1,ceili(library.size()/7.0))],23)
	btn(1680,304,112,"다음","next")
	for x in [[115,"번호"],[237,"스테이지 이름"],[819,"일반  /  승인본"],[1149,"고속  /  승인본"],[1516,"묶음 관리"]]: txt(x[0],412,x[1],21,S)
	for i in mini(7,library.size()-page*7):
		var idx=i+page*7
		var row=library[idx]
		var y=434+76*i
		var ref=":"+str(idx)
		txt(116,y+35,"%03d"%row.number,25,O)
		txt(237,y+35,row.name,24,A if row.folder==group else W,548)
		for k in 2:
			var lvl=row.levels[k]
			var x=806+320*k
			btn(x,y,199,status[lvl] if lvl>=0 else "+ 만들기","variant"+str(k)+ref,lvl==4)
			if row.approved[k]: btn(x+207,y,90,"승인","approved"+str(k)+ref)
		btn(1460,y,102,"이름","rename"+ref)
		btn(1572,y,102,"폴더","dir"+ref)
		btn(1684,y,106,"삭제","trash"+ref)
	if not library: txt(528,644,"저장한 스테이지가 없거나 검색 결과가 없습니다.",31,S)
	txt(116,1008,message if message!="" else "상태 버튼으로 열기   ·   + 만들기는 반대 속도의 배치를 복사합니다.   ·   승인 버튼은 별도 사본을 엽니다.",22,S)

func prompt(kind,folder=""):
	dialog=kind
	target=folder
	search.hide()
	if kind!="trash":
		name_box.text=Catalog.label(folder) if folder!="" else proposed
		if kind=="numeric":
			var v=numeric[1].get(numeric[2],numeric[6] if numeric.size()==7 else 0) if numeric[1] is Dictionary else numeric[1][numeric[2]]
			name_box.text=str(snappedf(v,0.001))
		name_box.show()
		name_box.grab_focus()
		name_box.select_all()
	queue_redraw()

func draw_dialog():
	buttons=[]
	draw_rect(Rect2(0,0,1920,1080),Color("020815eb"))
	box(Rect2(482,325,956,430),B)
	txt(545,412,numeric[0]+" 직접 입력" if dialog=="numeric" else "스테이지 묶음 삭제" if dialog=="trash" else "스테이지 이름   /   최대 28자",34,A)
	if dialog=="numeric":
		var hint="정수" if integer_value() else "숫자"
		txt(545,583,("다시 입력하세요    ·    " if invalid else "")+hint+"   %s ~ %s      /      Enter 적용     Esc 취소"%[numeric[4],numeric[5]],23,O if invalid else S)
	elif dialog=="trash":
		txt(545,505,target.get_file(),25,W,816)
		txt(545,573,"일반·고속과 승인본을 함께 Workshop/Trash로 옮깁니다.",24,O)
	else: txt(545,583,"일반·고속에 같은 이름을 사용합니다. 번호는 자동으로 붙습니다.",22,S)
	btn(953,649,184,"취소","cancel")
	btn(1156,649,205,"적용" if dialog=="numeric" else "삭제 확인" if dialog=="trash" else "이름 적용","apply",true)

func close_dialog():
	dialog=""
	name_box.hide()
	search.visible=browser
	queue_redraw()

func integer_value():
	return numeric[0] in ["모양","곡선","시드","목표 시간","등장 수","전체 상한","일반","타겟","경로"]

func apply_dialog():
	if dialog=="numeric":
		var raw=name_box.text.strip_edges()
		var val=raw.to_float()
		if not raw.is_valid_float() or not is_finite(val) or val<numeric[4] or val>numeric[5] or (integer_value() and val!=floor(val)):
			invalid=true
			name_box.grab_focus()
			name_box.select_all()
			queue_redraw()
			return
		adjust(numeric,0,snappedf(val,0.001))
		close_dialog()
		return
	var title=Catalog.clean(name_box.text)
	if dialog=="trash":
		if Catalog.discard(target):
			if target==group: open_data(template(tab,1,false))
			message="휴지통으로 이동했습니다."
		else: message="이동 실패   ·   열려 있는 파일을 확인하세요."
	elif title=="": return
	elif target!="":
		var renamed=Catalog.rename(target,title)
		if renamed=="": message="이름 변경 실패   ·   파일 사용 여부를 확인하세요."
		else:
			if group==target: group=renamed
			message="이름 변경 완료"
	else:
		proposed=title
		edited=true
		save()
	note=message if target!="" else note
	close_dialog()
	if browser: refresh_library()

func open_variant(row,k,approved):
	var folder=row.folder
	var path=Catalog.variant(folder,bool(k),approved)
	var create=not FileAccess.file_exists(path)
	if create:
		path=Catalog.variant(folder,not bool(k))
		if not FileAccess.file_exists(path): path=Catalog.variant(folder,not bool(k),true)
		if not FileAccess.file_exists(path): path=Catalog.variant(folder,bool(k),true)
	var data=Catalog.fetch(path)
	if not data.has_all(["uid","index","mode","fast_speed","id","review"]) or int(data.mode)!=tab:
		message="이 파일을 열 수 없습니다."
		return
	if create and FileAccess.file_exists(Catalog.variant(folder,bool(k),true)):
		path=Catalog.variant(folder,bool(k),true)
		data=Catalog.fetch(path)
		create=false
		approved=true
	if create and data.fast_speed!=bool(k):
		if data.mode!=0:
			var old="fast" if data.fast_speed else "normal"
			data["fast" if k else "normal"]=data[old]
			data.erase(old)
		data.fast_speed=bool(k)
	open_data(data,folder)
	if approved or create:
		new_id()
		if create: group=folder
		else: proposed=Catalog.label(folder).left(24)+" 사본"
		edited=true
		note="배치를 그대로 복사했습니다. 속도에 맞게 위치와 간격을 조정하고 재검증하세요." if create else "승인본의 사본을 열었습니다."
	act("close")

func manage(cmd):
	match cmd:
		"apply": apply_dialog()
		"cancel": close_dialog()
		"name": prompt("rename",group)
		"sort": sort_id=(sort_id+1)%3; filter_rows()
		"root":
			DirAccess.make_dir_recursive_absolute(Catalog.ROOT)
			OS.shell_open(ProjectSettings.globalize_path(Catalog.ROOT))
		"open":
			if edited and not save(): return
			tab=int(d.mode)
			message=""
			search.clear()
			search.show()
			browser=true
			refresh_library()
		"prev": page=maxi(0,page-1)
		"next":
			if (page+1)*7<library.size(): page+=1
		"close": browser=false; search.hide()
		_:
			if cmd.begins_with("tab"):
				tab=int(cmd.right(1))
				message=""
				search.clear()
				refresh_library()
			elif cmd.contains(":"):
				var action=cmd.get_slice(":",0)
				var row=library[int(cmd.get_slice(":",1))]
				if action in ["rename","trash"]: prompt(action,row.folder)
				elif action=="dir": OS.shell_open(ProjectSettings.globalize_path(row.folder))
				else: open_variant(row,int(action.right(1)),action.begins_with("approved"))
			else: return false
	queue_redraw()
	return true

func act(cmd):
	if manage(cmd): return
	if cmd!="approve": confirm=false
	drag=false
	if cmd.begins_with("value"):
		numeric=params[int(cmd.right(1))]
		invalid=false
		prompt("numeric")
		return
	elif cmd.begins_with("view"):
		match cmd:
			"view0": change_height(0.4,1)
			"view1": change_height(-0.4,1)
			"view2": change_height(0,0.65)
			"view3": change_height(0,1.0/0.65)
			"view4": frame_run()
	elif cmd.begins_with("tool"):
		jump_arc.clear()
		tool=int(cmd.substr(4))
		selected=null
		if tools[tool]=="높이 찍기": note="목표 높이에 클릭해 앞 지점과 연결   ·   흰 점 드래그로 위치와 높이 조정   ·   출발점 고정"
		if tools[tool] in ENEMIES: note=tools[tool]+"   ·   "+["이동하며 미사일 발사","등장 높이를 유지하며 수평 이동","등장 순간의 플레이어 위치로 이동","붉게 빛난 뒤 돌진"][tool-3]+"   /   지도 클릭으로 배치"
		if tools[tool]=="곡선": note="두 흰 점 사이에서 원하는 높이를 클릭하거나 위아래로 드래그하세요."
		if tools[tool]=="도약 보기": note="지면을 클릭해 기본 속도에서 한 번 점프하는 경로를 확인하세요."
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
		act("close")
	else:
		match cmd:
			"round":
				if current() and current()[4]=="지형": round_corner(current()[1])
			"save": save()
			"new","copy":
				if edited and not save(): return
				var old_title=Catalog.label(group) if group!="" else proposed
				open_data(d.duplicate(true))
				new_id()
				proposed=old_title.left(24)+" 사본" if cmd=="copy" else "새 스테이지"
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
				note="새 작업본   ·   "+proposed+"   /   이름 변경 후 저장하세요"
			"undo":
				if undo:
					var history=undo.duplicate()
					var prev=history.pop_back()
					var pos=section
					open_data(prev,group)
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
				jump_arc.clear()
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
	if group=="" and not save(): return
	if not ensure_group(): note="저장 폴더를 다시 열어 주세요"; return
	var path=group+"/maps/"+Catalog.SPEEDS[int(d.fast_speed)]+"/"
	if DirAccess.make_dir_recursive_absolute(path)!=OK: note="출력 폴더 오류"; return
	exporting=true
	var pos=section
	var limits=Vector2(view_bottom,view_top)
	selected=null
	var ok=true
	for i in range(-1,ceili(d.duration/5.0)):
		overview=i<0
		section=maxi(i,0)
		if d.mode==0: frame_run()
		note=("전체 지도   ·   " if overview else "구간 %02d   ·   "%(section+1))+group.get_file()
		queue_redraw()
		await RenderingServer.frame_post_draw
		var img=get_viewport().get_texture().get_image()
		if img.save_png(path+("00_full" if overview else "%02d"%(i+1))+".png")!=OK: ok=false
	section=pos
	view_bottom=limits.x
	view_top=limits.y
	view_section=section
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
	if dialog!="":
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE: close_dialog()
		elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			for b in buttons:
				if b[1] in ["apply","cancel"] and b[0].has_point(e.position): act(b[1]); return
		return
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
			KEY_ESCAPE: tool=0; selected=null; drag=false
		queue_redraw()
	if playing: return
	if e is InputEventMouseMotion and d.mode==0 and tools[tool]=="높이 찍기" and not browser: queue_redraw()
	if e is InputEventMouseMotion and drag and main_rect().has_point(e.position):
		if anchor!=null:
			if anchor.distance_to(e.position)<4: return
			remember()
			anchor=null
		var p=point(e.position)
		if tools[tool]=="곡선": bend_at(bend_x,p.y)
		else: move_to(p.x,p.y)
	if not e is InputEventMouseButton: return
	if not e.pressed:
		drag=false
		return
	if e.button_index==MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b[0].has_point(e.position): act(b[1]); return
	if browser: return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if d.mode==0 and (e.shift_pressed or e.ctrl_pressed):
			var up=e.button_index==MOUSE_BUTTON_WHEEL_UP
			if e.shift_pressed: change_height(0.2 if up else -0.2,1)
			else: change_height(0,0.8 if up else 1.25)
			return
		section=clampi(section+(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,ceili(d.duration/5.0)-1)
	elif mini_rect().has_point(e.position):
		section=floori((e.position.x-mini_rect().position.x)/mini_rect().size.x*ceili(d.duration/5.0))
	elif main_rect().has_point(e.position):
		var p=point(e.position)
		selected=null
		if tool and tools[tool]!="높이 찍기" and e.button_index==MOUSE_BUTTON_LEFT:
			add_at(p.x,p.y)
			if tools[tool]=="곡선" and selected:
				bend_x=p.x
				anchor=null
				drag=true
		else:
			var best=28.0
			for m in markers:
				var dist=world(m[2],m[3],main_rect(),false).distance_to(e.position)
				if dist<best:
					best=dist
					selected=m[0][m[1]]
			if not selected and tools[tool]=="높이 찍기" and e.button_index==MOUSE_BUTTON_LEFT:
				add_at(p.x,p.y)
				list_objects()
				if selected: drag=true; anchor=null
			elif selected:
				if e.button_index==MOUSE_BUTTON_RIGHT: remove_item()
				else: anchor=e.position; drag=true
	queue_redraw()
