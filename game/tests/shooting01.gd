extends SceneTree
const Motion=preload("res://modes/flight/motion.gd")
const Defaults=preload("res://data/flight.tres")
const Planner=preload("res://modes/flight/planner.gd")
var errors=0

func check(ok,msg):
	if not ok:
		printerr("FAIL ",msg)
		errors+=1

func trial(rocks):
	var layout={"rocks":rocks,"forks":[]}
	var sample={"kind":"shooting","duration":60,"start":[576,540],"safety":3,"normal":layout}
	return Motion.new(sample,Defaults.values,false)

func combat_checks():
	var m=trial([])
	for i in 3:
		var before=m.y
		m.press()
		check(is_equal_approx(m.combat.active.back().y,before),"fire before rise")
		m.advance(0.2)
	m.advance(0.3)
	check(m.combat.fired==3 and absf(m.vy)<0.001,"three taps and apex")
	var stack=[[620,540,140,1,"R007"],[620,540,140,1,"R003"],[620,540,140,1,"R009"]]
	m=trial(stack)
	m.press()
	m.press()
	m.advance(0.4)
	check(m.combat.destroyed.keys()==["R003"] and m.combat.effects.size()==1 and m.combat.active.is_empty(),"simultaneous shots")
	m=trial(stack+[[620,540,140,1,"M008"]])
	m.press()
	m.advance(0.4)
	check(m.combat.destroyed.is_empty() and m.combat.active.is_empty(),"meteor priority")
	m=trial([[172,540,110,1,"R001"]])
	m.press()
	check(m.combat.destroyed.has("R001"),"zero distance")
	m=trial([[650,540,140,1,"R001"],[880,540,140,1,"R002"]])
	m.press()
	m.advance(0.10)
	m.combat.fire(m.t,m.launch,m.field)
	m.advance(0.4)
	check(m.combat.destroyed.size()==2,"follow-up passes removed target")
	m=trial([[1600,540,140,1,"R001"]])
	m.press()
	m.advance(0.7)
	check(m.combat.destroyed.has("R001") and m.combat.destroyed.R001<3,"early shot")
	m=trial([[1900,540,140,1,"R001"]])
	m.press()
	m.advance(0.7)
	check(m.combat.destroyed.is_empty() and m.combat.active.is_empty(),"screen edge")
	m=trial([[400,540,140,1,"R001"]])
	m.advance(1)
	check(m.outcome=="crack","ship contact")
	m.press()
	check(m.combat.fired==0,"late input")
	var target=m.t
	m=trial([[400,540,140,1,"R001"]])
	m.target=target
	m.advance(1)
	check(m.outcome=="success","exact finish")
	m=trial([[400,540,140,1,"R001"]])
	m.target=target+0.01
	m.advance(1)
	check(m.outcome=="crack","just before finish")
	for extra in [false,true]:
		var rocks=[[400,540,140,1,"R001"]]
		if extra: rocks.append([400,540,140,1,"R002"])
		m=trial(rocks)
		m.combat.fire(0,Vector2(670,540),m.field)
		m.combat.next_at=target
		m.combat.active[0].at=target
		m.advance(0.6)
		check(m.combat.destroyed.size()==1,"removed on contact")
		check(m.hit_ids==(["R002"] if extra else []),"surviving contact")

func _init():
	combat_checks()
	for n in range(1,4):
		var stage=JSON.parse_string(FileAccess.get_file_as_string("res://data/shooting%02d.json"%n))
		for fast in [false,true]:
			var m=Motion.new(stage,Defaults.values,fast)
			check(m.field.issues.is_empty(),m.field.issues)
			var ids={}
			for a in m.field.pieces:
				check(not ids.has(a.id),a.id)
				ids[a.id]=true
				var overlaps=0
				for b in m.field.pieces:
					if a.id==b.id or not a.box.intersects(b.box): continue
					if Geometry2D.intersect_polygons(a.poly,b.poly).is_empty(): continue
					check(a.red==b.red,[n,fast,a.id,b.id])
					if b.red: overlaps+=1
				check(overlaps<=2,a.id)
			for attack in [false,true]:
				var path=Planner.plan(stage,Defaults.values,fast,int(attack))
				var test=Planner.replay(stage,Defaults.values,fast,path,attack)
				print(n," ",fast," attack=",attack," ",test.outcome," t=",test.t," ",test.hit_ids," kills=",test.combat.destroyed.size()," gap=",test.min_gap)
				check(test.outcome=="success" and not path.is_empty(),"route")
				check((test.combat.destroyed.size()>0)==attack,"damage")
	print("SHOOTING FAILURES ",errors)
	quit(errors)
