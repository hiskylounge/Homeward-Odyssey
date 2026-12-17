extends SceneTree
const Sim=preload("res://modes/run/simulation.gd")
const COURSE=preload("res://data/run_01.tres")
const Geo=preload("res://modes/run/meteor_geometry.gd")
var failed:=0
var checks:=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func rules():
	var m=Sim.new(COURSE,false,Sim.route("RUN_06",false),2.5,111)
	var f=m.skyfall
	for fast in [false,true]:
		var field=Sim.route("RUN_06",fast)
		check(field.layout.caps=={"normal":4.0,"path":0.0,"target":2.0},"06 caps")
		check(is_equal_approx(field.layout.weather.period,5.5/1.5),"06 frequency")
		for stage in ["RUN_07","RUN_08"]:
			check(Sim.route(stage,fast).layout.weather.period==5.5,"other stages")
	var tuned=Sim.new(COURSE,true,Sim.route("RUN_08",true),2.5,123)
	check(tuned.track.layout.caps=={"normal":3.0,"path":2.0,"target":1.0},"08 caps")
	tuned.skyfall.cfg.total=2
	tuned.skyfall.reserve(tuned)
	tuned.skyfall.reserve(tuned)
	check(tuned.skyfall.pending.size()==2,"overall reservation limit")
	tuned.skyfall.active.append(tuned.skyfall.pending.pop_front())
	tuned.skyfall.reserve(tuned)
	check(tuned.skyfall.pending.size()==1,"include live bodies")
	for j in 359: m.step()
	check(f.logbook.is_empty(),"safe zone")
	m.step()
	check(f.pending.size()+f.active.size()==6,"first cycle")
	f.reserve(m)
	check(f.pending.size()+f.active.size()==6,"no double reserve")
	check(is_equal_approx(f.next_cycle,3+5.5/1.5*2),"reservation spacing")
	var slot={"kind":"target","id":"test"}
	m.camera.locked=0
	f.attempt(m,slot)
	check(f.logbook.back().reason=="control","locked target")
	m.camera.locked=-1
	m.press()
	m.press()
	f.attempt(m,slot)
	check(f.logbook.back().reason=="control","spent")
	m=Sim.new(COURSE,true,Sim.route("RUN_06",true),2.5,103)
	m.track.layout.caps={"target":0,"normal":0,"path":0}
	for j in 740: m.step()
	check(m.skyfall.logbook.is_empty(),"zero cap")
	var rock={"x":1000.0,"y":500.0,"vx":0.0,"vy":-800.0,"at":0.0,"r":30.0}
	Geo.environment(m,rock)
	check(absf(rock.stop-.5875)<.000001 and rock.surface=="T01","floor")
	m=Sim.new(COURSE,false,Sim.route("RUN_07",false))
	rock.x=m.obstacles.items[0].x
	Geo.environment(m,rock)
	check(rock.surface=="O01" and rock.stop<.5875,"obstacle shields")
	m=Sim.new(COURSE,false,Sim.route("RUN_08",false))
	rock.x=m.track.parts[0].right+60
	rock.y=-15.0
	rock.vx=-600.0
	Geo.environment(m,rock)
	check(absf(rock.stop-.05)<.00001,"vertical side")
	check(absf(Geo.edge(100,30,-10000,0,15,0,60)-.0085)<.000001,"sweep")
	m=Sim.new(COURSE,false,Sim.route("RUN_06",false))
	for j in 180: m.step()
	var target=m.skyfall.candidate(m,slot)
	Geo.environment(m,target)
	m.skyfall.active.append(target)
	for j in 140: m.step()
	check(m.fail=="METEOR" and m.now<target.aim,"no input hit")
	check(m.skyfall.pending.is_empty(),"clear on finish")
	var snap=m.sample()
	m.step()
	check(snap==m.sample(),"frozen")

func travel(id:String,fast:bool,run_seed:int):
	var m=Sim.new(COURSE,fast,Sim.route(id,fast),2.5,run_seed)
	var f=m.skyfall
	var plan:=[]
	var idx:=0
	var totals:={}
	var accepted:=[]
	var max_tick:=0
	var valid:=true
	for j in 5000:
		if plan and plan[0]==m.tick:
			plan.pop_front()
			m.press()
		elif not plan and not f.active and not m.air:
			var x=f.next_feature(m)
			if x>m.x and x-m.x<m.speed*.54: m.press()
		var started:=Time.get_ticks_usec()
		m.step()
		max_tick=maxi(max_tick,Time.get_ticks_usec()-started)
		while idx<f.logbook.size():
			var row=f.logbook[idx]
			idx+=1
			if row.event=="spawn":
				plan.clear()
				for offset in row.route: plan.append(m.tick+offset)
				var b=row.body
				accepted.append(b.id)
				totals[b.kind]=totals.get(b.kind,0)+1
				check(b.at>=3 and b.vy<0 and b.vx<=0 and b.stop>=b.aim,"admission")
				check(b.y>=m.camera.base+972*m.zoom_out+b.r-1.1 or b.x>=m.x+1344*m.zoom_out+b.r-1.1,"boundary")
		var count:={}
		for b in f.active+f.pending:
			count[b.kind]=count.get(b.kind,0)+1
			if count[b.kind]>m.track.layout.caps[b.kind]: valid=false
		if m.clock.result or m.clock.paused: break
	print(m.clock.stage_id," seed ",run_seed," ",m.now," ",m.fail," ",totals," peak_us ",f.peak_us," frame ",max_tick)
	check(valid,"caps")
	check(m.clock.result.get("success",false),"witness "+m.clock.stage_id)
	check(f.pending.is_empty(),"pending")
	check(not accepted.is_empty(),"no spawns")

func _initialize():
	rules()
	for id in ["RUN_06","RUN_07","RUN_08"]:
		for fast in [false,true]:
			for run_seed in ([123,2,7,77,830,2026] if "--stress" in OS.get_cmdline_user_args() else [123]):
				travel(id,fast,run_seed)
	print("METEORS ",checks," FAILED ",failed)
	quit(1 if failed else 0)
