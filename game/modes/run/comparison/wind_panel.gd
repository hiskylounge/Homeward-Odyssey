extends "res://modes/run/comparison/panel.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const PATH="user://crust_air.cfg"
const SPECS=[
	["중력 1   (배)",.25,3,.01],["풍속  (px/s)",0,500,5],
	["중력 2   (배)",.25,3,.01],["강풍  (초)",1,10,.1],
	["중력 3   (배)",.25,3,.01],["무풍  (초)",1,10,.1]]
const ORDER=[0,3,1,4,2,5]

func _ready():
	values=Route.DEFAULT_AIR.duplicate()
	build_panel("행성 환경    /    중력과 바람","왼쪽은 1 · 2 · 3번의 중력 배율입니다. 오른쪽 바람 설정은 세 코스에 똑같이 적용됩니다.",SPECS)
	label_at("바람   W",380,602,210)
	for i in 4: buttons.append(button(Route.WINDS[i],603+i*230,592,210,choose.bind(i)))
	label_at("교대풍은 순풍과 역풍이 번갈아 붑니다. 공중에서 풍속의 100%, 지상 이동 중 20%가 적용됩니다.",380,682,1175,23)
	note=label_at("",380,749,1160,24,Color("ffbf77"))
	button("기본값",380,859,220,fill.bind(Route.DEFAULT_AIR))
	button("취소   Esc",626,859,250,hide)
	button("저장 후 현재 코스 재시작",905,859,595,apply_settings).add_theme_stylebox_override("normal",box(Color("13796f")))
	var cfg=ConfigFile.new()
	if cfg.load(PATH)==OK:
		var data=cfg.get_value("air","values",[])
		if data is Array and data.size()==7 and data.all(func(v):return typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(v)):
			fill(data)
			values=read_fields()
	hide()

func fill(data):
	for i in 6: fields[i].value=data[ORDER[i]]
	choose(int(data[6]))

func read_fields():
	var a=values.duplicate()
	for i in 6:
		if fields[i].get_line_edit().has_focus(): fields[i].apply()
		a[ORDER[i]]=fields[i].value
	a[6]=chosen
	return a

func choose(index):
	chosen=clampi(index,0,3)
	for i in 4:
		buttons[i].add_theme_stylebox_override("normal",box(Color("13796f") if i==chosen else Color("243e59")))
		buttons[i].text=("✓  " if i==chosen else "")+Route.WINDS[i]

func adjust(i,d):
	fields[i].value+=d*(.05 if i%2==0 else fields[i].step)

func _process(_dt):
	if not visible: return
	note.text="중력 0.25~3.00배   ·   숫자 클릭 후 직접 입력   ·   고중력에서는 일부 절벽을 넘기 어려울 수 있습니다."

func save_air():
	var cfg=ConfigFile.new()
	cfg.set_value("air","values",values)
	if cfg.save(PATH)!=OK: push_warning("중력 설정 저장 실패")

func apply_settings():
	values=read_fields()
	save_air()
	hide()
	board.change_air(true)
