extends "res://modes/run/meteors.gd"
# Isolated falls in the descent, followed by three showers in the basin.
const TRIGGERS=[11400,13300,25500,27350,29450]
const SETS=[
	[[0,890,1.68,-265,625]],
	[[0,1020,1.82,250,590]],
	[[0,890,1.66,-285,640],[0,30,1.66,225,640]],
	[[0,890,1.62,210,640],[.3,380,2.0,-305,630],[.60,-100,2.30,240,600]],
	[[0,930,1.75,-305,610],[0,65,1.75,245,620],[0,487,1.75,-60,610]]
]
var triggers=[]
var next_at=0.0
const DEFAULTS=[3.0,5.0,1,3,75,0.35,0]
const STYLES=["혼합","동시","시차"]
var tuning=DEFAULTS.duplicate()
var stagger=false
var multi=0
var total=0
var timed=false

var waves=[]
var due=[]
var started=0.0
var burst_size=0

func _init(settings:Dictionary,seed_id:int,mode:int):
	super(settings,seed_id)
	timed=mode==2
	if timed:
		rng.seed=seed_id*104729+19
		next_at=rng.randf_range(0.7,1.35)
		stagger=rng.randf()<.5
		return
	for i in TRIGGERS.size():
		triggers.append(TRIGGERS[i]+rng.randi_range(-65,65))
		var rows=SETS[i].duplicate(true)
		for row in rows:
			row[1]+=rng.randi_range(-35,35)
			row[3]*=rng.randf_range(.88,1.12)
		waves.append(rows)

# Positions and launch order are locked at the beginning of each rain burst.
func rain(m):
	# One independently seeded stream per burst keeps the other bursts comparable.
	rng.seed=seed_value*104729+19+pin_cursor*7919
	var interval=lerpf(tuning[0],tuning[1],rng.randf())
	var count=mini(int(tuning[3]),int(tuning[2])+floori(rng.randf()*(1+tuning[3]-tuning[2])))
	if count>1:
		stagger=not stagger if tuning[6]==0 else tuning[6]==2
		multi+=1
	var speed=tuning[4]*.01
	var wind=rng.randf_range(190,465)*(1 if rng.randf()<.5 else -1)
	var near=0 if rng.randf()<.48 else rng.randi_range(-360,280)
	var bins=[rng.randi_range(655,960),near,rng.randi_range(325,525),rng.randi_range(-590,-380),rng.randi_range(1090,1260),rng.randi_range(1390,1550)]
	var duration=rng.randf_range(1.25,1.6)/speed
	if rng.randf()<.35 and count==1: bins[0]=near
	for j in count:
		var lag=tuning[5]*j if stagger else 0.0
		var vx=wind if j==0 else (-wind*rng.randf_range(.55,1.15) if j%2 else rng.randf_range(-130,130))
		due.append([m.now+lag,m.x+bins[j],duration,vx*speed,rng.randf_range(735,1030)*speed,m.y,"%d-%d"%[pin_cursor+1,j+1]])
	due.sort_custom(func(a,b):return a[0]<b[0])
	burst_size=count
	next_at+=interval

func drop_pins(m):
	if timed and m.now>=next_at:
		rain(m)
	elif not timed and pin_cursor<waves.size() and m.x>=triggers[pin_cursor]:
		due=waves[pin_cursor].duplicate(true)
		for shot in due: shot[1]+=triggers[pin_cursor]
	else:
		release_due(m)
		return
	started=m.now
	if not timed: burst_size=due.size()
	pin_cursor+=1
	release_due(m)

func release_due(m):
	while due and m.now+0.000001>=due.front()[0]+(0.0 if timed else started):
		var row=due.pop_front()
		var x=clampf(row[1],0,m.finish_x)
		var flight=row[2] if timed else row[2]-(m.now-started)
		var k=m.track.index(x)
		var s=m.track.parts[k]
		if x>s.right and k+1<m.track.parts.size():
			var right=m.track.parts[k+1]
			if right.left-x<x-s.right: s=right
			x=clampf(x,s.left,s.right)
		var r=cfg.radius.normal
		var b={"id":row[6] if timed else "%d-%d"%[pin_cursor,burst_size-due.size()],"kind":"normal","at":m.now,
			"x":x-row[3]*flight,"y":s.height(x)+r+row[4]*flight,
			"vx":row[3],"vy":-row[4],"r":r,"aim":0.0,"jump_tick":-1,"double_tick":-1,"fixed":true}
		if timed:
			# Leave a visible approach even over deep drops.
			b.vy=-maxf(row[4],(row[5]+800-s.height(x))/flight)
			b.y=s.height(x)+r-b.vy*flight
		Geo.environment(m,b)
		if timed and b.stop<m.now+flight:
			# Match first terrain contact even on slopes or when a rock intercepts the ray.
			var factor=(b.stop-m.now)/flight
			b.vx*=factor
			b.vy*=factor
			b.stop=m.now+flight
		total+=1
		active.append(b)
		logbook.append({"event":"spawn","time":m.now,"body":b})
