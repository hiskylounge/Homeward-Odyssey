extends RefCounted
const Planet=preload("res://editor/planet_panel.gd")
const TYPES=preload("res://editor/planet_run.gd").TYPES
const KEYS=["v","w","calm","height"]
var active=false
var draft={}
var disabled={}
var fields=[]

static func defaults(i):
	var z={"style":1 if i==1 else 0}
	for j in Planet.VALUES[i].size(): z[KEYS[j]]=Planet.VALUES[i][j][1]
	if i<=1: z.height=420.0
	return z

static func label(row):
	var names=[]
	var fx=row.get("effects",{})
	for i in 8:
		if fx.has(str(i)): names.append(TYPES[i])
	if fx.get("shield",not row.one_way): names.append("차폐")
	return " · ".join(names)

func open(ui):
	active=true
	ui.drag=false
	disabled={}
	draft=ui.selected.get("effects",{}).duplicate(true)
	ui.queue_redraw()

func draw(ui):
	fields=[]
	ui.txt(88,73,"RUN    /    독립 지형 기믹",34,ui.A)
	ui.txt(680,73,"X %d     높이 %+d     길이 %d px"%[ui.selected.x,ui.selected.y,ui.selected.width],24,ui.W)
	ui.txt(88,123,"항목을 눌러 사용 여부를 바꾸고 숫자를 눌러 값을 입력하세요. 중력과 바람은 지형 위의 지정 높이까지 적용됩니다.",23,ui.S)
	for i in 8:
		var y=158+i*86
		var key=str(i)
		var on=draft.has(key)
		ui.draw_rect(Rect2(88,y,8,52),Color(Planet.COLORS[i]))
		ui.btn(110,y,252,TYPES[i]+("    ON" if on else "    OFF"),"toggle"+key,on)
		if not on: continue
		var z=draft[key]
		var x=396
		if Planet.STYLES.has(i):
			ui.btn(x,y,183,Planet.STYLES[i][int(z.style)],"style"+key)
			x+=202
		for j in 4:
			var k=KEYS[j]
			if not z.has(k): continue
			var p=Planet.VALUES[i][j] if j<3 else ["적용 높이 px",420,1,100000]
			ui.txt(x,y+34,p[0],21,ui.S)
			ui.btn(x+143,y,132,str(snappedf(z[k],.001)),"field"+str(fields.size()))
			fields.append([p[0],z,k,1,p[2],p[3]])
			x+=302
		if i==4: ui.txt(x,y+34,"밟은 뒤 지정 시간이 지나면 사라집니다.",21,ui.S)
		if i==3: ui.txt(x,y+34,"첫 접촉 때 한 번 분출합니다.",21,ui.S)
		if i==7: ui.txt(x,y+34,"밟으면 이 지형 위로 상승합니다.",21,ui.S)
	var shield=draft.get("shield",not ui.selected.one_way)
	ui.btn(110,846,252,"운석 차폐    "+("ON" if shield else "OFF"),"shield",shield)
	ui.txt(396,881,"기본값은 전체 충돌에서 ON, 상단 착지에서 OFF입니다. 운석 배치는 별똥별 도구를 사용하세요.",22,ui.S)
	ui.txt(110,946,"균열·융기·침하 중 한 가지만 선택할 수 있습니다. 다른 항목은 함께 사용할 수 있습니다.",21,ui.O)
	ui.btn(110,980,245,"기본값 복원","reset")
	ui.btn(1320,980,208,"취소","cancel_fx")
	ui.btn(1546,980,266,"이 지형에 적용","save_fx",true)

func action(ui,cmd):
	if cmd.begins_with("toggle"):
		var k=cmd.right(1)
		if draft.has(k):
			disabled[k]=draft[k]
			draft.erase(k)
		else:
			if k in ["4","5","6"]:
				for other in ["4","5","6"]:
					if draft.has(other):
						disabled[other]=draft[other]
						draft.erase(other)
			draft[k]=disabled.get(k,defaults(int(k)))
	elif cmd.begins_with("style"):
		var k=cmd.right(1)
		draft[k].style=(int(draft[k].style)+1)%Planet.STYLES[int(k)].size()
	elif cmd.begins_with("field"):
		ui.numeric=fields[int(cmd.substr(5))]
		ui.invalid=false
		ui.prompt("numeric")
	elif cmd=="shield": draft.shield=not draft.get("shield",not ui.selected.one_way)
	elif cmd=="reset":
		disabled={}
		draft={}
	elif cmd=="cancel_fx": active=false
	elif cmd=="save_fx":
		active=false
		if draft!=ui.selected.get("effects",{}):
			ui.remember()
			if draft.is_empty(): ui.selected.erase("effects")
			else: ui.selected.effects=draft.duplicate(true)
			ui.rebuild()
			ui.frame_run()
			ui.note="독립 지형 기믹 적용   ·   "+label(ui.selected)+"   /   저장 버튼으로 보관"
	ui.queue_redraw()

func handle(ui,e):
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE: action(ui,"cancel_fx")
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		for b in ui.buttons:
			if b[0].has_point(e.position):
				action(ui,b[1])
				return
