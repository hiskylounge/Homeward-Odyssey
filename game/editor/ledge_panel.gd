extends RefCounted
const Planet=preload("res://editor/planet_panel.gd")
const TYPES=preload("res://editor/planet_run.gd").TYPES
const KEYS=["v","w","calm","height"]
const OPTIONS={
	"move":[["이동 X px",400,-100000,100000],["이동 Y px",0,-100000,100000],["속도 px/s",200,1,5000],["끝 대기 초",0.5,0,120]],
	"blink":[["표시 초",2,0.1,120],["숨김 초",1,0.1,120],["첫 등장 초",0,0,120],["소멸 예고 초",0.5,0,120]]
}
const PARAMS={"move":["dx","dy","speed","pause"],"blink":["show","hide","delay","warning"]}
var active=false

static func platform_defaults(k):
	var z={"ride":false,"loop":true} if k=="move" else {}
	for i in 4: z[PARAMS[k][i]]=OPTIONS[k][i][1]
	return z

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
	if row.get("underpass",false): names.append("하단 길")
	var fx=row.get("effects",{})
	for i in 8:
		if fx.has(str(i)): names.append(TYPES[i])
	if fx.has("move"): names.append("이동")
	if fx.has("blink"): names.append("점멸")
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
		var y=142+i*66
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
	ui.btn(1540,34,272,"운석 차폐    "+("ON" if shield else "OFF"),"shield",shield)
	for key in ["move","blink"]:
		var y=682 if key=="move" else 825
		var on=draft.has(key)
		ui.draw_rect(Rect2(88,y,8,52),ui.A if key=="move" else ui.O)
		ui.btn(110,y,252,("이동 발판" if key=="move" else "점멸 발판")+("    ON" if on else "    OFF"),"toggle"+key,on)
		if not on: continue
		var z=draft[key]
		for i in 4:
			var x=396+i*350
			var p=OPTIONS[key][i]
			var k=PARAMS[key][i]
			ui.txt(x,y+34,p[0],22,ui.S)
			ui.btn(x+158,y,160,str(snappedf(z[k],.001)),"field"+str(fields.size()))
			fields.append([p[0],z,k,1,p[2],p[3]])
		if key=="move":
			ui.btn(396,748,222,"착지 후 출발" if z.ride else "상시 이동","ride",z.ride)
			ui.btn(637,748,173,"왕복" if z.loop else "편도","loop",z.loop)
			ui.txt(840,782,"+X 오른쪽   +Y 위쪽    ·    왕복 시 양 끝에서 대기" if z.dx or z.dy else "이동 X 또는 Y를 0 이외의 값으로 입력하세요.",22,ui.S if z.dx or z.dy else ui.O)
	ui.txt(110,930,"이동과 점멸은 함께 사용 가능   ·   균열·융기·침하와는 별도 사용   ·   숨김 중에도 이동하며 예고는 표시 시간 안에 포함됩니다.",21,ui.O)
	ui.btn(110,980,245,"기본값 복원","reset")
	if ui.selected.get("underpass",false):
		var both=draft.get("up_exit",false)
		ui.btn(388,980,250,"옆 + 위 합류" if both else "자동 합류","up_exit",both)
		ui.txt(662,1015,"옆길이 열리면 위 합류도 함께 쓸지 선택하세요.",21,ui.S)
	ui.btn(1320,980,208,"취소","cancel_fx")
	ui.btn(1546,980,266,"이 지형에 적용","save_fx",true)

func action(ui,cmd):
	if cmd.begins_with("toggle"):
		var k=cmd.substr(6)
		if draft.has(k):
			disabled[k]=draft[k]
			draft.erase(k)
		else:
			if k in ["4","5","6","move","blink"]:
				for other in ["4","5","6","move","blink"]:
					if OPTIONS.has(k) and OPTIONS.has(other): continue
					if draft.has(other):
						disabled[other]=draft[other]
						draft.erase(other)
			draft[k]=disabled.get(k,platform_defaults(k) if OPTIONS.has(k) else defaults(int(k)))
	elif cmd in ["ride","loop"]: draft.move[cmd]=not draft.move[cmd]
	elif cmd.begins_with("style"):
		var k=cmd.right(1)
		draft[k].style=(int(draft[k].style)+1)%Planet.STYLES[int(k)].size()
	elif cmd.begins_with("field"):
		ui.numeric=fields[int(cmd.substr(5))]
		ui.invalid=false
		ui.prompt("numeric")
	elif cmd=="shield": draft.shield=not draft.get("shield",not ui.selected.one_way)
	elif cmd=="up_exit":
		if draft.get("up_exit",false): draft.erase("up_exit")
		else: draft.up_exit=true
	elif cmd=="reset":
		disabled={}
		draft={}
	elif cmd=="cancel_fx": active=false
	elif cmd=="save_fx":
		if draft.has("move") and not draft.move.dx and not draft.move.dy: return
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
