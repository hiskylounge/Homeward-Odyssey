extends "res://modes/run/free_run.gd"
## Identical FREE course in all trials. Distance, not a timer, ends the run.
const DATA=preload("res://data/run_01.tres")
const LENGTH=35500.0
const STARTS=[0,4700,10600,14700,20600,24700,31200]
const NAMES=["착륙 능선","층계 암반","하강 평원","단층 협곡","완만한 구릉","갈라진 분지","귀환 비탈"]
const Cross=preload("res://modes/run/comparison/cross.gd")
const SEEDS=[1001,1002,1003,1004,1005,1006,1007,1008,1009,1010,1011,1012]
# Independent weather streams for C.
const RAIN=[1005,1006,1008,1009,1011,1012,1013,1014,1015,1017,1020,1022]
# Each row ends at an absolute X, followed by the gap and step to the next
# solid surface. The optional pair gives the tangent angles of a curved ramp.
const PROFILE=[
	[600,0,0],[1330,0,0,0,18],[2000,0,0,18,0],[2600,0,0,0,-24],[3270,0,0,-24,0],[3920,0,0,0,14],[4600,0,0,14,0],
	[5450,0,145],[6200,0,185],[6890,0,-240],[7660,305,65],[8480,225,110],[9270,0,-210],[9920,350,-70],
	[10600,0,0],[11300,0,0,0,-19],[12000,0,0,-19,0],[14700,0,0],
	[15150,0,0,0,22],[15600,470,-110,22,0],[16600,0,0,0,-22],[17150,0,0,-22,0],
	[17600,0,0,0,19],[18000,1010,-60,19,0],[19800,415,110],[20600,0,0],
	[21500,0,0,0,16],[22300,0,0,16,0],[23200,0,0,0,-12],[24000,0,0,-12,0],[24700,0,0],
	[25300,0,135],[26700,340,65],[27600,0,-135],[27930,0,0,0,16],[28500,940,-95,16,0],
	[30150,350,75],[31200,0,0],
	[32100,0,0,0,-26],[33100,0,0,-26,0],[33450,0,0,0,21],[33900,965,-55,21,0],[35500,0,0]
]
var trial:=1
var pattern:=0

static func create(mode:int,pattern_id:=1001,entry:=-1):
	var data={"id":"D","seconds":60,"strips":[],"items":[],"groups":[{"id":"D","kind":"single"}]}
	var left=0
	for row in PROFILE:
		data.strips.append([row[0]-left,row[3] if row.size()>3 else 0,row[4] if row.size()>3 else 0,row[1],row[2]])
		left=row[0]+row[1]
	data.weather=JSON.parse_string(FileAccess.get_file_as_string("res://data/meteors.json")).rules
	data.weather.global_enabled=false
	data.weather.pins=Cross.TRIGGERS
	var field=Track.new(data)
	field.shapes=JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json")).types
	var m=load("res://modes/run/comparison/route.gd").new(DATA,false,field)
	m.trial=mode
	m.pattern=pattern_id
	m.skyfall=null
	if mode>1: m.skyfall=Cross.new(data.weather,RAIN[SEEDS.find(pattern_id)] if mode==3 else pattern_id,mode-1)
	m.finish_x=LENGTH
	m.clock.safety=0
	m.clock.elapsed=-1000000
	if entry>=0:
		m.x=STARTS[entry]
		m.part=field.index(m.x)
		m.y=field.parts[m.part].height(m.x)
		m.camera.base=m.y
		if mode==2: m.skyfall.pin_cursor=Cross.TRIGGERS.bsearch(m.x)
		m.clock.safety=0
		m.clock.elapsed=-800000
	m.steer(0)
	return m

func zone() -> int:
	return STARTS.bsearch(x,false)-1
