extends "res://modes/run/meteors.gd"
const CENTERS=[3580,7300,12310,20150,24850,27800,32000]
const ENTRY=[1800,5780,10600,18600,23280,26250,30150]
const COUNTS=[1,2,2,1,3,2,3]
var waves=[]
var due=[]
var started=0.0
var burst_size=0

func _init(settings:Dictionary,seed_id:int):
	super(settings,seed_id)
	for i in CENTERS.size():
		var at=CENTERS[i]+rng.randi_range(-35,35)
		var sign_x=1 if i in [0,2,5] else -1
		var rows=[
			[0.0,at,rng.randf_range(1.28,1.42),sign_x*rng.randf_range(240,390)],
			[0.0 if i in [1,4] else .16,at-260*sign_x,1.05 if i in [1,2,4] else 1.55,-sign_x*rng.randf_range(320,420)],
			[.38,at-rng.randi_range(145,260),1.86,rng.randf_range(480,660) if i!=6 else 0.0]]
		for row in rows: row.append(rng.randf_range(690,780))
		waves.append(rows)

func drop_pins(m):
	if pin_cursor<waves.size() and m.x>=CENTERS[pin_cursor]-810:
		started=m.now
		burst_size=1 if m.trial==1 else COUNTS[pin_cursor]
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
