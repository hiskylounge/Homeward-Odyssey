extends ColorRect
const Cross=preload("res://modes/run/comparison/cross.gd")
const FILE="user://gravity_weather.cfg"
const FIELDS=[
	["최소 간격  (초)",0.5,15,.1],["최대 간격  (초)",0.5,15,.1],
	["최소 개수",1,6,1],["최대 개수",1,6,1],
	["낙하 속도  (%)",40,150,5],["개별 시차  (초)",.05,1,.05]]
var fields=[]
var buttons=[]
var chosen=0
var note
var values=Cross.DEFAULTS.duplicate()
var board
const INK=Color("101f35")
const LIGHT=Color("e3edff")
const GREEN=Color("59e6d4")

func place(node,x,y,w,h):
	node.position=Vector2(x,y)
	node.custom_minimum_size=Vector2(w,h)
	node.size=Vector2(w,h)
	add_child(node)
	return node

func label_at(txt,x,y,w,size_px=26,col=LIGHT):
	var l=Label.new()
	l.text=txt
	l.add_theme_color_override("font_color",col)
	l.add_theme_font_size_override("font_size",size_px)
	return place(l,x,y,w,48)

func box(col):
	var style=StyleBoxFlat.new()
	style.bg_color=col
	style.set_corner_radius_all(8)
	return style

func button(txt,x,y,w,cb):
	var b=Button.new()
	b.text=txt
	b.pressed.connect(cb)
	b.add_theme_stylebox_override("normal",box(Color("243e59")))
	b.add_theme_stylebox_override("hover",box(Color("35647b")))
	b.add_theme_stylebox_override("pressed",box(Color("216758")))
	return place(b,x,y,w,66)

func build_panel(title,subtitle,specs):
	board=get_parent()
	size=Vector2(1920,1080)
	color=Color("040b19ed")
	theme=Theme.new()
	theme.default_font=board.font
	theme.default_font_size=27
	var bg=ColorRect.new()
	bg.color=INK
	place(bg,315,82,1290,916)
	label_at(title,380,126,900,41,GREEN)
	label_at(subtitle,380,201,1150,25)
	for i in 6:
		var f=specs[i]
		var x=380+(i%2)*600
		var y=280+floori(i/2.0)*101
		label_at(f[0],x,y+9,225)
		var spin=SpinBox.new()
		spin.min_value=f[1]
		spin.max_value=f[2]
		spin.step=f[3]
		spin.alignment=HORIZONTAL_ALIGNMENT_CENTER
		spin.get_line_edit().select_all_on_focus=true
		place(spin,x+294,y,156,66)
		fields.append(spin)
		button("−",x+223,y,62,adjust.bind(i,-1))
		button("+",x+459,y,62,adjust.bind(i,1))

func _ready():
	build_panel("환경    /    상시형 운석 설정","간격은 묶음의 시작 시점 기준입니다. 최소와 최대를 같게 설정하면 고정됩니다.",FIELDS)
	label_at("한 묶음 안에서",380,602,240)
	for i in 3: buttons.append(button(Cross.STYLES[i],603+i*314,592,289,choose.bind(i)))
	label_at("혼합은 2개 이상일 때 동시와 시차를 번갈아 적용합니다. 속도 100%가 이전 기준입니다.",380,682,1160,24)
	note=label_at("",380,749,1160,25,Color("ffbf77"))
	button("기본값",380,859,220,fill.bind(Cross.DEFAULTS))
	button("취소   Esc",626,859,250,hide)
	var b=button("상시형으로 재시작",905,859,595,apply_settings)
	b.add_theme_stylebox_override("normal",box(Color("13796f")))
	var cfg=ConfigFile.new()
	if cfg.load(FILE)==OK:
		var data=cfg.get_value("B","values",[])
		if data is Array and data.size()==7 and data.all(func(v):return typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(v)):
			fill(data)
			if valid(): values=read_fields()
	hide()

func read_fields():
	var a=[]
	for spin in fields:
		if spin.get_line_edit().has_focus(): spin.apply()
		a.append(spin.value)
	a[2]=int(a[2])
	a[3]=int(a[3])
	a.append(chosen)
	return a

func choose(index):
	chosen=clampi(index,0,2)
	for i in 3:
		buttons[i].add_theme_stylebox_override("normal",box(Color("13796f") if i==chosen else Color("243e59")))
		buttons[i].text=("✓  " if i==chosen else "")+Cross.STYLES[i]

func adjust(i,d):
	if fields[i].get_line_edit().has_focus(): fields[i].apply()
	fields[i].value+=fields[i].step*d

func fill(data):
	for i in 6: fields[i].value=data[i]
	choose(int(data[6]))
	note.text="숫자 클릭으로 직접 입력   ·   간격 0.5~15초   ·   1~6개   ·   속도 40~150%   ·   시차 0.05~1초"

func _process(_dt):
	if not visible: return
	var text_hint="숫자 클릭으로 직접 입력   ·   간격 0.5~15초   ·   1~6개   ·   속도 40~150%   ·   시차 0.05~1초"
	if not valid():
		text_hint="최대 간격과 최대 개수는 각각 최소값 이상이어야 합니다."
	elif fields[0].value<160.0/fields[4].value+(0.0 if chosen==1 else fields[5].value*(fields[3].value-1)):
		text_hint="묶음이 겹칠 수 있습니다. 앞 운석이 닿기 전에 다음 운석비가 시작될 수 있습니다."
	if note.text!=text_hint: note.text=text_hint

func open():
	board.pending=0
	fill(values)
	show()

func valid():
	return fields[0].value<=fields[1].value and fields[2].value<=fields[3].value

func apply_settings():
	var a=read_fields()
	if not valid():
		note.text="최대 간격과 최대 개수는 각각 최소값 이상이어야 합니다."
		return
	values=a
	var cfg=ConfigFile.new()
	cfg.set_value("B","values",values)
	if cfg.save(FILE)!=OK: push_warning("운석 설정 저장 실패")
	hide()
	board.records.fill("")
	board.weather=3
	board.launch(board.mode,board.entry)

func summary():
	return "%.1f~%.1f초   ·   %d~%d개   ·   %d%%   ·   %s"%[values[0],values[1],values[2],values[3],values[4],Cross.STYLES[values[6]]]
