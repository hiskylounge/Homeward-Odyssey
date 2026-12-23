extends "res://modes/run/free_run.gd"
const DATA=preload("res://data/run_01.tres")
const LENGTH=8400.0
const NAMES=["물결 능선","층계 절벽","갈라진 분지"]
const NOTES=["끊김 없는 오르막과 내리막","높이가 다른 암반과 짧은 틈","비탈을 지나 넓은 균열과 연속 착지"]
const ENTRY=[[0,2840,5560],[0,2880,5650],[0,2780,5740]]
# End x, gap, height delta, optional incoming and outgoing slope.
const PROFILES=[
	[[470,0,0],[990,0,0,0,28],[1550,0,0,28,0],[2230,0,0,0,-31],[2840,0,0,-31,0],
	[3410,0,0,0,17],[3790,0,0,17,0],[4100,0,0,0,-21],[4480,0,0,-21,0],
	[4880,0,0,0,32],[5560,0,0,32,0],[6450,0,0,0,-34],[7290,0,0,-34,0],
	[7690,0,0,0,23],[8100,0,0,23,0],[8400,0,0]],
	[[930,0,145],[1650,0,190],[2310,0,-240],[3430,290,90],[4240,240,135],
	[4930,0,-295],[6060,330,70],[6710,250,90],[7410,340,-155],[8400,0,0]],
	[[450,0,0],[880,0,0,0,22],[1360,490,-100,22,0],[2260,0,0,0,-26],[2780,0,0,-26,0],
	[3340,0,0,0,19],[3710,1030,-80,19,0],[5120,0,0,0,-18],[5610,0,0,-18,0],
	[6150,435,85],[6970,970,-90],[8400,0,0]]
]
static func field(mode:int):
	var data={"id":"Terrain","seconds":60,"strips":[]}
	var left=0
	for row in PROFILES[mode-1]:
		data.strips.append([row[0]-left,row[3] if row.size()>3 else 0,row[4] if row.size()>3 else 0,row[1],row[2]])
		left=row[0]+row[1]
	return Track.new(data)

static func create(mode:int,entry:=0):
	var track_data=field(mode)
	var m=load("res://modes/run/comparison/route.gd").new(DATA,false,track_data)
	m.finish_x=LENGTH
	m.x=ENTRY[mode-1][entry]
	m.part=track_data.index(m.x)
	m.y=track_data.parts[m.part].height(m.x)
	m.angle=track_data.parts[m.part].angle(m.x)
	m.camera.base=m.y
	m.clock.elapsed=-550000
	m.steer(0)
	return m
