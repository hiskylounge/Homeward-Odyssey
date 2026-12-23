extends "res://modes/run/meteors.gd"
# One impact per chosen anchor. Seeded at launch, never rerolled on a frame.
var drops=[]
const SPEED=preload("res://data/run_01.tres")
func _init(settings:Dictionary,seed_id:int):
	super(settings,seed_id)
	for at in settings.pins:
		var x=at+rng.randf_range(-145,85)
		var lead=rng.randf_range(1.20,1.52)
		var vx=rng.randf_range(165,335)*rng.randi_range(-1,1)
		drops.append([x,lead,vx,rng.randf_range(680,835),rng.randf_range(-75,85)])

	# For sparse showers keep impacts spread over the route.
	if settings.has("drop_count") and settings.drop_count<8:
		var sparse=[]
		for i in settings.drop_count: sparse.append(drops[[3,6,0,5,2,7,1,4][i]])
		drops=sparse
	# Preserve RNG order, then process in the order triggers are reached.
	drops.sort_custom(func(a,b): return trigger(a)<trigger(b))

func trigger(row) -> float:
	return row[0]-SPEED.base_speed*row[1]+row[4]

func drop_pins(m):
	if pin_cursor>=drops.size(): return
	var row=drops[pin_cursor]
	var x=row[0]
	var lead=row[1]
	if m.x<trigger(row): return
	pin_cursor+=1
	var ground=m.track.parts[m.track.index(x)]
	var r=cfg.radius.normal
	var b={"id":"P%03d"%pin_cursor,"kind":"normal","at":m.now,
		"x":x-row[2]*lead,"y":ground.height(x)+r+row[3]*lead,
		"vx":row[2],"vy":-row[3],"r":r,"aim":0.0,"jump_tick":-1,"double_tick":-1,"fixed":true}
	Geo.environment(m,b)
	active.append(b)
	logbook.append({"event":"spawn","time":m.now,"body":b})
