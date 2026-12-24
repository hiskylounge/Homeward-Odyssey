extends RefCounted
const Run=preload("res://editor/grade_run.gd")
const FIELDS=[
	["오르막 10° 배율","up10",.3,1.5,.05],["내리막 10° 배율","down10",.5,2,.05],
	["오르막 20° 이상","up20",.3,1.5,.05],["내리막 20° 이상","down20",.5,2,.05],
	["최소 경사각 (°)","angle",0,45,1],["최소 수평 길이 (px)","length",0,100000,50],
	["최소 낙차 (px)","drop",0,100000,25],["평지 가속 유지 (초)","hold",0,5,.1]]
var active=false
var draft={}
func open(ui):
	draft=ui.d.get("grade",Run.DEFAULT).duplicate(true)
	active=true
	ui.drag=false
	ui.queue_redraw()

func draw(ui):
	ui.box(Rect2(155,72,1610,934),ui.B)
	ui.txt(225,157,"RUN    /    경사와 슬라이딩",40,ui.A)
	ui.txt(225,219,"낮은 언덕에서도 경사에 맞춰 가감속합니다.  0° · 10° · 20° 사이의 속도는 각도에 따라 달라집니다.",26,ui.W)
	for i in FIELDS.size():
		var f=FIELDS[i]
		var x=225+(i%2)*760
		var y=275+floori(i/2.0)*106
		ui.txt(x,y+36,f[0],26,ui.W if i<4 else ui.O)
		ui.btn(x+301,y,63,"−","dec"+str(i))
		ui.btn(x+375,y,190,str(snappedf(draft[f[1]],.001)),"num"+str(i))
		ui.btn(x+576,y,63,"+","inc"+str(i))
	ui.txt(225,733,"자동    /    끊기지 않는 내리막 전체의 길이와 낙차를 검사하고, 최소 각도에 도달하면 슬라이딩을 시작합니다.",24,ui.O)
	ui.txt(225,785,"도약 보기에서 내리막을 클릭하면 해당 구간만 허용하거나 금지할 수 있습니다. 빙판은 기존 미끄럼 규칙을 따릅니다.",23,ui.S)
	ui.btn(225,873,244,"기본 수치","reset")
	ui.btn(490,873,310,"구간 지정 초기화","rules")
	ui.btn(1160,873,220,"취소","cancel")
	ui.btn(1400,873,250,"맵에 적용","apply",true)

func handle(ui,e):
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		active=false
		ui.queue_redraw()
	if not e is InputEventMouseButton or not e.pressed or e.button_index!=MOUSE_BUTTON_LEFT: return
	for b in ui.buttons:
		if not b[0].has_point(e.position): continue
		var cmd=b[1]
		match cmd:
			"cancel": active=false
			"reset":
				for f in FIELDS: draft[f[1]]=Run.DEFAULT[f[1]]
			"rules": draft.rules=[]
			"apply":
				active=false
				ui.remember()
				ui.d.grade=draft
				ui.rebuild()
			_:
				var f=FIELDS[int(cmd.right(1))]
				if cmd.begins_with("num"):
					ui.numeric=[f[0],draft,f[1],f[4],f[2],f[3]]
					ui.invalid=false
					ui.prompt("numeric")
				else: draft[f[1]]=clampf(snappedf(draft[f[1]]+(1 if cmd.begins_with("inc") else -1)*f[4],.001),f[2],f[3])
		ui.queue_redraw()
		return
