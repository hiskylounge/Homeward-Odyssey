extends "res://modes/run/meteors.gd"
const CENTERS=[3430,7240,12310,20150,24850,27800,32340]
const ENTRY=[2020,5780,10600,18600,23280,26250,30150]
# Each triplet lists reveal delay, impact distance from trigger, impact time, horizontal and downward speeds.
const SETS=[
	[[0,-155,1.05,245,750],[0,310,1.24,-230,730],[.22,565,1.54,-380,675]],
	[[0,485,1.00,340,840],[.1,780,1.36,-300,610],[.45,998,1.78,190,690]],
	[[0,60,1.18,0,710],[.1,330,1.40,415,635],[0,835,1.54,-245,630]],
	[[0,175,1.04,-430,825],[.12,410,1.25,-385,780],[.36,812,1.46,410,720]],
	[[0,332,1.10,420,730],[0,632,1.18,0,790],[.23,860,1.46,-320,675]],
	[[0,90,1.34,-390,600],[.28,505,1.07,290,910],[.12,817,1.53,0,655]],
	[[0,290,1.17,-445,705],[.1,690,1.24,350,790],[.42,965,1.86,0,595]]
]
var types=[]
var waves=[]
var due=[]
var started=0.0
var burst_size=0

func _init(settings:Dictionary,seed_id:int,mode:int):
	super(settings,seed_id)
	types=range(SETS.size())
	for j in range(types.size()-1,0,-1):
		var k=rng.randi_range(0,j)
		var tmp=types[j]
		types[j]=types[k]
		types[k]=tmp
	for i in CENTERS.size():
		if mode==1: types[i]=1
		var rows=SETS[types[i]].duplicate(true)
		for row in rows:
			row[1]+=CENTERS[i]-810
			if mode!=1:
				row[1]+=rng.randi_range(-18,18)
				row[2]+=rng.randf_range(-.025,.025)
				row[3]*=rng.randf_range(.92,1.08)
				row[4]*=rng.randf_range(.94,1.06)
		rows.sort_custom(func(a,b):return a[0]<b[0])
		waves.append(rows)

func drop_pins(m):
	if pin_cursor<waves.size() and m.x>=CENTERS[pin_cursor]-810:
		started=m.now
		burst_size=3
		due=waves[pin_cursor].slice(0,burst_size)
		pin_cursor+=1
	while due and m.now-started>=due.front()[0]:
		var row=due.pop_front()
		var x=row[1]
		var flight=row[2]-(m.now-started)
		var s=m.track.parts[m.track.index(x)]
		var r=cfg.radius.normal
		var b={"id":"%d-%d"%[pin_cursor,burst_size-due.size()],"kind":"normal","at":m.now,
			"x":x-row[3]*flight,"y":s.height(x)+r+row[4]*flight,
			"vx":row[3],"vy":-row[4],"r":r,"aim":0.0,"jump_tick":-1,"double_tick":-1,"fixed":true}
		Geo.environment(m,b)
		active.append(b)
		logbook.append({"event":"spawn","time":m.now,"body":b})
