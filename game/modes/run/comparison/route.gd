extends "res://modes/run/free_run.gd"
## Identical FREE course in all trials. Distance, not a timer, ends the run.
const DATA=preload("res://data/run_01.tres")
const LENGTH=34200.0
const STARTS=[0,4000,7850,12300,16300,20700,24900,31300]
const NAMES=["착륙 평원","계단 암반","단층 협곡","하강 능선","파손된 도크","깊은 균열","기지 외벽","귀환 지점"]
const ROCKS={2600:"S02",6350:"M01",11300:"S01",15300:"M01",19500:"S02",23800:"M01",26900:"S02",30500:"M01",33300:"S01"}
const Cross=preload("res://modes/run/comparison/cross.gd")
const SEEDS=[1001,1002,1003,1004,1005,1006,1007,1008,1009,1010,1011,1012]
# Each row ends at an absolute X, followed by the gap and step to the next
# solid surface. The optional pair gives the tangent angles of a curved ramp.
const PROFILE=[
	[800,0,0,0,13],[1600,0,0,13,0],[4000,0,155],
	[4800,0,180],[5660,0,-130],[7850,340,0],
	[8800,255,130],[9360,1080,0],[12300,0,0],
	[13200,0,0,0,-25],[14100,0,0,-25,0],[16300,0,145],
	[17020,0,170],[17800,290,-280],[18420,0,145],[20700,1070,-50],
	[22700,490,90],[24900,0,0],
	[25700,0,0,0,18],[26500,0,0,18,0],[28400,260,0],
	[28980,1040,0],[29800,0,155],[31300,0,-180],
	[32000,0,0,0,-14],[32700,0,0,-14,0],[34200,0,0]
]
var front:=-780.0
var trial:=1
var chase:=false
var pursuit_speed:=635.0
var pattern:=0

static func create(mode:int,pattern_id:=1001,entry:=-1):
	var data={"id":"D","seconds":60,"strips":[],"items":[],"groups":[{"id":"D","kind":"single"}]}
	var left=0
	for row in PROFILE:
		data.strips.append([row[0]-left,row[3] if row.size()>3 else 0,row[4] if row.size()>3 else 0,row[1],row[2]])
		left=row[0]+row[1]
	for at in ROCKS:
		data.items.append({"id":"R%d"%at,"group":"D","type":ROCKS[at],"x":at})
	data.weather=JSON.parse_string(FileAccess.get_file_as_string("res://data/meteors.json")).rules
	data.weather.global_enabled=false
	data.weather.pins=Cross.CENTERS
	var field=Track.new(data)
	field.shapes=JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json")).types
	var m=load("res://modes/run/comparison/route.gd").new(DATA,false,field)
	m.trial=mode
	m.chase=mode==3
	m.pattern=pattern_id
	m.skyfall=Cross.new(data.weather,m.pattern)
	m.finish_x=LENGTH
	if entry>=0:
		m.x=Cross.ENTRY[entry]
		m.front=m.x-780
		m.part=field.index(m.x)
		m.y=field.parts[m.part].height(m.x)
		m.camera.base=m.y
		m.skyfall.pin_cursor=entry
		m.clock.safety=0
	m.steer(0)
	return m

func zone() -> int:
	return STARTS.bsearch(x,false)-1

func move_interval(dt:float):
	super.move_interval(dt)
	if not chase or forecast or fail: return
	pursuit_speed=lerpf(520,635,smoothstep(460,680,x-front))
	front+=pursuit_speed*dt
	if x<=front: fail="COLLAPSE"
