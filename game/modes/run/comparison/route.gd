extends "res://modes/run/free_run.gd"
## Identical FREE course in all trials. Distance, not a timer, ends the run.
const DATA=preload("res://data/run_01.tres")
const LENGTH=34200.0
const STARTS=[0,4000,7850,12300,16300,20700,24900,31300]
const NAMES=["착륙 평원","계단 암반","단층 협곡","하강 능선","파손된 도크","깊은 균열","기지 외벽","귀환 지점"]
const ROCKS={2600:"S02",6350:"M01",11300:"S01",15300:"M01",19500:"S02",23800:"M01",26900:"S02",30500:"M01",33300:"S01"}
const PINS=[3650,7460,12250,14200,20500,24800,27900,32000]
# Add in waves across the entire course so raising the count preserves
# the existing impacts for a given seed. Keep targets on solid ground.
const EXTRA=[5220,10650,16000,17300,22100,25800,29400,33790,
	3000,6800,13050,18900,23380,27400,31000,32700,
	4400,8470,11750,14700,19950,25300,28670,31510]
const MAX_COUNT=32
const MIN_RATE=1
const MAX_RATE=900
var slow_rate:=520
var fast_rate:=635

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
const RATE=510.0
var front:=-1350.0
var trial:=1

var chase:=false
var pursuit_speed:=RATE
var pattern:=0

static func create(mode:int,pattern_id:=0,count:=8,low:=520,high:=635):
	var data={"id":"D","seconds":60,"strips":[],"items":[],"groups":[]}
	var left=0
	for row in PROFILE:
		data.strips.append([row[0]-left,row[3] if row.size()>3 else 0,row[4] if row.size()>3 else 0,row[1],row[2]])
		left=row[0]+row[1]
	if mode>=2:
		data.groups=[{"id":"D","kind":"single"}]
		for at in ROCKS:
			data.items.append({"id":"R%d"%at,"group":"D","type":ROCKS[at],"x":at})
		data.weather=JSON.parse_string(FileAccess.get_file_as_string("res://data/meteors.json")).rules
		data.weather.global_enabled=false
		data.weather.pins=PINS
		if mode>=5:
			data.weather.drop_count=clampi(count,0,MAX_COUNT)
			data.weather.pins=(PINS+EXTRA).slice(0,maxi(8,data.weather.drop_count))
	var field=Track.new(data)
	field.shapes=JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json")).types
	var m=load("res://modes/run/comparison/route.gd").new(DATA,false,field)
	m.trial=mode
	m.chase=mode in [3,4,6]
	if mode in [4,6]:
		m.front=-780.0
		if mode==6:
			m.slow_rate=clampi(low,MIN_RATE,MAX_RATE)
			m.fast_rate=clampi(high,m.slow_rate,MAX_RATE)
		m.pursuit_speed=m.fast_rate
	if mode>=5:
		m.pattern=pattern_id if pattern_id else randi_range(1000,9999)
		m.skyfall=preload("res://modes/run/comparison/shower.gd").new(data.weather,m.pattern)
	m.finish_x=LENGTH
	m.steer(0)
	return m

func zone() -> int:
	return STARTS.bsearch(x,false)-1

func move_interval(dt:float):
	super.move_interval(dt)
	if not chase or forecast or fail: return
	if trial==3:
		# Cap the lead, so the crumbling ground remains relevant after a long sprint.
		front=maxf(front+RATE*dt,x-1600.0)
	else:
		# Catch the runner on long straights. Reward recovery after a short stop.
		pursuit_speed=lerpf(slow_rate,fast_rate,smoothstep(460,680,x-front))
		front+=pursuit_speed*dt
	if x<=front: fail="COLLAPSE"
