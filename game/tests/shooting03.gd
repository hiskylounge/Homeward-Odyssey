extends SceneTree
const Planner=preload("res://modes/flight/planner.gd")
const Defaults=preload("res://data/flight.tres")
const Motion=preload("res://modes/flight/motion.gd")
var errors=0
func check(ok,msg):
	if not ok:
		printerr("FAIL ",msg)
		errors+=1
func dummy(rocks=[]):
	var layout={"waves":[],"interval":0,"forks":[],"rocks":rocks}
	var data={"kind":"shooting","enemy":"machine","normal":layout,"duration":60,"safety":3,"start":[576,540]}
	var m=Motion.new(data,Defaults.values,false)
	var h=m.hunt
	h.id="S001"
	h.phase="charge"
	h.origin=Vector2(1536,540)
	h.until=0.5
	h.course=[540,750,900,710,849]
	return m

func cases():
	var m=dummy()
	var h=m.hunt
	m.advance(0.5)
	check(h.emitted==1 and h.missiles.size()==1,"first release")
	m.combat.fire(m.t,Vector2(1290,540),m.field)
	m.advance(0.3)
	check(h.kills==1 and h.missiles.size()==1,"opposing missiles cross and survive kill")
	m.advance(0.8)
	check(m.outcome=="enemy_shot" and m.hit_ids==["E001"],"posthumous hit")
	m=dummy()
	h=m.hunt
	var lead=(1536-h.R-1080-m.combat.length_px)/m.combat.speed
	m.advance(0.5-lead)
	m.combat.fire(m.t,Vector2(1080,540),m.field)
	m.advance(0.4)
	check(h.kills==1 and h.emitted==1,"simultaneous release")
	m=dummy()
	h=m.hunt
	h.phase="depart_done"
	h.velocity=Vector2(-576,0)
	h.until=2.77
	m.advance(2)
	check(m.outcome=="machine" and m.hit_ids==["S001"],"departing body")
	for enabled in [true,false]:
		m=dummy([[850,540,120,1,"R007"],[850,540,120,1,"R003"]])
		m.hunt.break_red=enabled
		m.advance(1.28)
		check(m.hunt.missiles.is_empty(),"red absorbs")
		check(m.combat.destroyed.keys()==(["R003"] if enabled else []),"red switch and tie")
	m=dummy([[850,540,120,1,"R003"],[850,540,120,1,"M008"]])
	m.advance(1.28)
	check(m.combat.destroyed.is_empty() and m.hunt.missiles.is_empty(),"blue first")

func _init():
	cases()
	for n in range(7,10):
		var stage=JSON.parse_string(FileAccess.get_file_as_string("res://data/shooting%02d.json"%n))
		for fast in [false,true]:
			var layout=stage["fast" if fast else "normal"]
			var probe=Motion.new(stage,Defaults.values,fast)
			check(probe.field.issues.is_empty(),probe.field.issues)
			for w in layout.waves:
				for course in w.paths:
					check(probe.hunt.safe_route(probe,w.at,course),[n,fast,w.id,course])
			for attack in [false,true]:
				var path=Planner.plan(stage,Defaults.values,fast,int(attack))
				var m=Planner.replay(stage,Defaults.values,fast,path,attack)
				var h=m.hunt
				for i in 2:
					var copy=stage.duplicate(true)
					for w in copy["fast" if fast else "normal"].waves: w.paths=[w.paths[i]]
					var replay=Planner.replay(copy,Defaults.values,fast,path,attack)
					check(replay.outcome=="success",[n,fast,i,attack,replay.t,replay.outcome])
				print(n," ",fast," ",attack," ",m.outcome," t=",m.t," ",m.hit_ids," ",[h.spawned,h.kills,h.emitted,h.escaped,h.broken])
				check(m.outcome=="success","route")
				check(h.spawned==h.waves.size(),"schedule")
				check((h.kills>0)==attack,"fire")
				if n==9 and attack: check(h.broken>0,"break")
				if not attack:
					check(h.emitted==h.spawned*6,"volleys")
					var start=0.0
					var count=0
					for ev in m.combat.events:
						if ev[1]=="engage":
							start=ev[0]
							count=0
						if ev[1]=="enemy_fire":
							check(absf(ev[0]-start-0.5-1.25*count)<0.00001,ev)
							if count==5: check(absf(ev[4]+h.R-528)<0.001,"last shot")
							count+=1
	print("MACHINE FAILURES ",errors)
	quit(errors)
