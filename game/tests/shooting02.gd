extends SceneTree
const Planner=preload("res://modes/flight/planner.gd")
const Defaults=preload("res://data/flight.tres")
var errors=0

func check(ok,msg):
	if not ok:
		printerr("FAIL ",msg)
		errors+=1

const Motion=preload("res://modes/flight/motion.gd")

func trial():
	var data={"waves":[{"at":3.0,"id":"P001","heights":[540]}],"interval":3,"rocks":[],"forks":[]}
	var stage={"duration":60,"kind":"shooting","normal":data,"safety":3,"start":[576,540]}
	var m=Motion.new(stage,Defaults.values,false)
	m.advance(3)
	# Keep the ship level after the spawn to measure a horizontal collision.
	m.safety=30
	return m

func transitions():
	var m=trial()
	var h=m.hunt
	check(h.phase=="approach" and h.velocity.x==-576,"approach")
	m.advance(h.until-m.t)
	check(h.phase=="charge" and h.locked==Vector2(576,540),"lock")
	var at=m.t
	m.advance(0.5)
	check(h.phase=="dash" and is_equal_approx(h.velocity.length(),1536),"dash")
	m.advance(0.4)
	check(m.outcome=="predator" and m.hit_ids==["P001"],"contact")
	check(absf(m.t-at-0.5-(576-h.R-m.radius.x)/1536)<0.00001,"contact time")
	m=trial()
	m.advance(m.hunt.until-m.t)
	m.press()
	m.advance(0.6)
	check(m.hunt.kills==1 and m.hunt.phase=="","kill before dash")
	m=trial()
	m.advance(m.hunt.until-m.t)
	m.combat.enabled=false
	m.press()
	m.advance(0.5)
	check(m.hunt.locked.y==540 and m.y<420,"no tracking")
	m.press()
	m.advance(0.9)
	check(m.hunt.escaped==1 and m.outcome=="","one pass")
	m=trial()
	m.advance(m.hunt.until-m.t)
	var c=m.combat
	var lead=(576-m.hunt.R-c.length_px-m.size.x/2)/c.speed
	m.advance(0.5-lead)
	m.press()
	m.advance(0.51)
	check(m.hunt.kills==1 and not c.events.any(func(e):return e[1]=="dash"),"kill on release")

func _init():
	transitions()
	for n in range(4,7):
		var stage=JSON.parse_string(FileAccess.get_file_as_string("res://data/shooting%02d.json"%n))
		for fast in [false,true]:
			for attack in [false,true]:
				var path=Planner.plan(stage,Defaults.values,fast,int(attack))
				var m=Planner.replay(stage,Defaults.values,fast,path,attack)
				var h=m.hunt
				print(n," ",fast," ",attack," ",m.outcome," t=",m.t," ",m.hit_ids," ",[h.spawned,h.kills,h.blocked,h.escaped]," ",h.choices," ",m.combat.destroyed.keys())
				check(m.outcome=="success","route")
				check(h.spawned==h.waves.size(),"schedule")
				check((h.kills>0)==attack,"fire")
				if n==6:
					check(h.blocked>0,"block")
					check(m.combat.events.filter(func(e):return e[1]=="break").size()==(4 if attack else 0),"chain")
				for choice in 4:
					var copy=stage.duplicate(true)
					for wave in copy["fast" if fast else "normal"].waves:
						wave.heights=[wave.heights[choice%wave.heights.size()]]
					var alt=Planner.replay(copy,Defaults.values,fast,path,attack)
					check(alt.outcome=="success",[n,fast,attack,choice,alt.t,alt.hit_ids])
	print("PREDATOR FAILURES ",errors)
	quit(errors)
