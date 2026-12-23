extends RefCounted
const Run=preload("res://editor/planet_run.gd")
const COLORS=["b798ff","6ae2ce","74caff","ffd578","f38d91","8edd91","ffa466","ff684e"]
const VALUES=[
	[["중력 배율",.5,.1,5]],
	[["풍속 px/s",270,1,1200],["바람 초",3,.4,60],["휴지 초",3,0,60]],
	[["미끄럼 초",1.2,.05,10]],
	[["분출 배율",1.65,.1,5]],
	[["붕괴 지연 초",.85,.05,30]],
	[["이동 px",200,1,1800],["이동 초",.7,.1,20]],
	[["이동 px",200,1,1800],["이동 초",.7,.1,20]],
	[["속도 px/s",100,1,1500],["최고 수위 px",90,1,2000]]
]
const STYLES={1:["순풍","역풍","교대풍"],5:["접근 융기","탑승 융기"],7:["지속 상승","주기 상승"]}
const GRID=Rect2(232,300,1620,416)
var active=false
var idx=-1
var lane=-1
var start=0.0
var stop=0.0
var hint=""
var fields=[]

func env(ui):
	return ui.d.get("planet",{"gravity":1.0,"zones":[]})

func enter(ui):
	active=true
	idx=-1
	lane=-1
	hint=""
	ui.drag=false
	ui.queue_redraw()

func commit(ui,data):
	ui.remember()
	if data.gravity==1 and not data.zones: ui.d.erase("planet")
	else: ui.d.planet=data
	hint=""
	ui.queue_redraw()

func put(ui,z,i):
	var data=env(ui).duplicate(true)
	var others=data.zones.duplicate()
	if i>=0: others.remove_at(i)
	hint=Run.issue(ui,z,others)
	if hint: return
	if i<0:
		idx=data.zones.size()
		data.zones.append(z)
	else: data.zones[i]=z
	ui.section=clampi(floori(z.a/5),0,int(ui.d.duration/5)-1)
	commit(ui,data)

func add_zone(ui,k,a,b):
	var z={"kind":k,"a":a,"b":b,"style":1 if k==1 else 0}
	for j in VALUES[k].size(): z[["v","w","calm"][j]]=VALUES[k][j][1]
	put(ui,z,-1)

func apply(ui,val):
	var key=ui.numeric[2]
	ui.close_dialog()
	if key=="gravity":
		var data=env(ui).duplicate(true)
		data.gravity=val
		commit(ui,data)
	else:
		var z=env(ui).zones[idx].duplicate()
		z[key]=val
		put(ui,z,idx)

func bar(ui,z):
	return Rect2(GRID.position.x+GRID.size.x*z.a/ui.d.duration,304+52*z.kind,maxf(5,GRID.size.x*(minf(z.b,ui.d.duration)-z.a)/ui.d.duration),44)

func paint(ui):
	var data=env(ui)
	ui.txt(54,68,"RUN    /    행성 환경",34,ui.A)
	ui.txt(407,66,"%d초    ·    %s    %s"%[ui.d.duration,"FREE" if ui.free_preview else "AUTO","미저장" if ui.dirty else ""],24,ui.S)
	for i in 5: ui.btn(928+190*i,30,174,["실행 취소","저장","구간 시험","처음부터","지형 편집"][i],["undo","save","part","play","exit"][i],i==4)
	ui.txt(54,153,"기본 중력",25)
	ui.btn(50,173,156,"× %.3f"%data.gravity,"gravity")
	ui.paint(Rect2(232,109,1620,129),true)
	var step=1620.0*5/ui.d.duration
	ui.draw_rect(Rect2(232+step*ui.section,109,step,129),ui.A,false,2)
	ui.txt(52,278,"위치 기준",21,ui.S)
	ui.box(GRID,ui.B)
	for i in int(ui.d.duration/5)+1:
		var x=232+1620.0*i*5/ui.d.duration
		ui.txt(x-9,278,"%d s"%(i*5),20,ui.S)
		ui.draw_line(Vector2(x,300),Vector2(x,716),ui.EDGE,2)
	for k in 8:
		var y=300+k*52
		ui.txt(56,y+35,Run.TYPES[k],25,Color(COLORS[k]))
		ui.draw_line(Vector2(232,y),Vector2(1852,y),ui.EDGE,1)
	for i in data.zones.size():
		var z=data.zones[i]
		if z.a>=ui.d.duration: continue
		var rect=bar(ui,z)
		var ink=Color(COLORS[int(z.kind)])
		ui.draw_rect(rect,Color(ink,.84 if idx==i else .48))
		if i==idx: ui.draw_rect(rect,ui.W,false,3)
		if rect.size.x>120: ui.txt(rect.position.x+8,rect.position.y+30,"%.1f – %.1f"%[z.a,z.b],19,ui.B if idx==i else ui.W)
	if lane>=0:
		ui.draw_rect(bar(ui,{"a":minf(start,stop),"b":maxf(start,stop),"kind":lane}),Color(ui.A,.6))
	ui.box(Rect2(50,746,1802,200),ui.B)
	fields=[]
	if idx>=0:
		var z=data.zones[idx]
		var k=int(z.kind)
		ui.txt(80,797,Run.TYPES[k]+"    /    %.1f px"%((z.b-z.a)*ui.speed),27,Color(COLORS[k]))
		fields=[["시작 초",z,"a",.01,0,ui.d.duration],["끝 초",z,"b",.01,0,ui.d.duration]]
		for j in VALUES[k].size():
			var v=VALUES[k][j]
			fields.append([v[0],z,["v","w","calm"][j],.01,v[2],v[3]])
		for j in fields.size():
			var f=fields[j]
			ui.txt(85+j*240,850,f[0],21,ui.S)
			ui.btn(80+j*240,865,210,str(snappedf(z[f[2]],.001)),"num"+str(j))
		if STYLES.has(k): ui.btn(1300,865,235,STYLES[k][int(z.style)],"style")
		ui.btn(1610,865,209,"선택 삭제","remove")
	else:
		ui.txt(83,814,"원하는 항목의 빈 곳에서 시작점부터 끝점까지 드래그하세요.",28)
		ui.txt(83,881,"간헐천 · 균열 · 융기 · 침하는 한 평지 안에 배치하세요.    /    기본 중력은 좌측 상단에서 바꿀 수 있어요.",23,ui.S)
	ui.txt(55,997,hint if hint else "구간 클릭 후 숫자 입력    ·    유형 버튼으로 전환    ·    위 지형 클릭으로 시험 구간 선택    ·    Esc 지형 편집",23,ui.O if hint else ui.S)
	ui.txt(55,1048,"시험 시작  %d초    /    시간 눈금은 기본 속도 기준 위치입니다. 실제 도착 시간은 달라질 수 있습니다."%(ui.section*5),21,ui.A)

func command(ui,cmd):
	var data=env(ui).duplicate(true)
	lane=-1
	match cmd:
		"exit": active=false
		"save":
			ui.save()
			hint=ui.note
		"undo":
			ui.act("undo")
			enter(ui)
		"part","play":
			active=false
			ui.launch(cmd=="play")
			if not ui.playing:
				active=true
				hint=ui.note
		"remove":
			if idx>=0:
				data.zones.remove_at(idx)
				idx=-1
				commit(ui,data)
		"style":
			var z=data.zones[idx]
			z.style=(int(z.style)+1)%STYLES[int(z.kind)].size()
			commit(ui,data)
		_:
			ui.numeric=["기본 중력",data,"gravity",.01,.1,5] if cmd=="gravity" else fields[int(cmd.right(1))]
			ui.invalid=false
			ui.prompt("numeric")
	ui.queue_redraw()

func handle(ui,e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: command(ui,"exit")
			KEY_DELETE: command(ui,"remove")
			KEY_F5: command(ui,"play")
			KEY_Z: if e.ctrl_pressed: command(ui,"undo")
			KEY_S: if e.ctrl_pressed: command(ui,"save")
	if not (e is InputEventMouseButton or e is InputEventMouseMotion): return
	var p=e.position
	var t=clampf(snappedf((p.x-232)*ui.d.duration/1620,.01),0,ui.d.duration)
	if lane>=0:
		stop=t
		ui.queue_redraw()
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT: return
	if not e.pressed:
		if lane>=0 and start!=stop: add_zone(ui,lane,minf(start,stop),maxf(start,stop))
		lane=-1
		return
	for b in ui.buttons:
		if b[0].has_point(p):
			command(ui,b[1])
			return
	ui.queue_redraw()
	if Rect2(232,109,1620,129).has_point(p):
		ui.section=mini(floori(t/5),int(ui.d.duration/5)-1)
		return
	if not GRID.has_point(p): return
	hint=""
	idx=-1
	var zones=env(ui).zones
	for i in zones.size():
		if zones[i].a<ui.d.duration and bar(ui,zones[i]).has_point(p):
			idx=i
			ui.section=floori(zones[i].a/5)
			return
	lane=floori((p.y-300)/52)
	start=t
	stop=t
