extends SceneTree
const Sim=preload("res://modes/run/simulation.gd")
const COURSE=preload("res://data/run_01.tres")
var errors:=0
var checks:=0
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(msg)

func play(id:String,fast:bool,bridge:bool):
	var m:=Sim.new(COURSE,fast,Sim.route(id,fast))
	var ids:={}
	for o in m.obstacles.items:
		var strip=m.track.parts[m.track.index(o.x)]
		check(o.left>=m.speed*3 and not ids.has(o.id) and o.right<=strip.right and o.left>=strip.left and strip.change==0,"layout "+o.id)
		ids[o.id]=true
	var inputs:=[]
	var action:=[]
	var last_group:=""
	for o in m.obstacles.items:
		var both:bool=o.kind=="chain" or (o.kind=="choice" and bridge)
		if both and o.group==last_group: continue
		var lead:=.6
		if both: lead=.42
		elif o.kind=="choice": lead=.88 if last_group!=o.group else .34
		action.append([o.x-lead*m.speed,both,o.id])
		last_group=o.group
	var due:=-1
	var ready:=0.0
	var seen:={}
	var notice:=INF
	var wait:=INF
	for j in 4600:
		if m.clock.elapsed>=0:
			for o in m.obstacles.items:
				if o.left>m.x+1344*m.zoom_out: break
				if not seen.has(o.id): seen[o.id]=m.now
			if due==m.tick:
				check(m.air and m.press(),"double")
				inputs.append(m.tick)
				due=-1
			elif not action.is_empty() and m.x>=action[0][0]:
				var a:Array=action.pop_front()
				notice=minf(notice,m.now-seen.get(a[2],m.now))
				wait=minf(wait,m.now-ready)
				check(not m.air and m.press(),"takeoff "+a[2])
				inputs.append(m.tick)
				if a[1]: due=m.tick+51
		var air:=m.air
		m.step()
		if air and not m.air: ready=m.now
		if m.clock.result or m.clock.paused: break
	print(m.clock.stage_id," bridge ",bridge," ",m.now," ",m.fail," ",m.obstacles.contact," notice ",notice," wait ",wait," ",m.counts)
	check(m.clock.result.get("success",false) and action.is_empty(),"finish "+id)
	check(wait>=.499,"landing interval")
	return inputs

func boundary():
	for early in [0,1,1000]:
		var field:=Sim.route("RUN_04",false)
		field.shapes.S01=[[-36,0],[-36,64],[36,64],[36,0]]
		var m:=Sim.new(COURSE,false,field)
		m.x=3600-36-30-6+early*.0006
		m.clock.elapsed=59990000
		m.now=59.99
		m.step()
		print("deadline ",early," result ",m.clock.result," ",m.clock.elapsed)
		check(m.clock.result.get("success")== (early==0),"deadline "+str(early))
		check(m.clock.elapsed==60000000-early,"time "+str(early))

func geometry():
	var m:=Sim.new(COURSE,true,Sim.route("RUN_04",true))
	var a:Dictionary=m.obstacles.items[0]
	# A deliberately exaggerated speed crosses the entire object in one sweep.
	m.x=a.x-250
	var twin:=a.duplicate()
	twin.id="O00"
	m.obstacles.items.insert(1,twin)
	check(m.obstacles.sweep(m,.004,125000,false),"tunneling")
	check(m.obstacles.contact.ids==["O00","O01"] and m.x<a.left,"simultaneous")
	for fast in [false,true]:
		for hz in [60,120]:
			Engine.physics_ticks_per_second=hz
			m=Sim.new(COURSE,fast,Sim.route("RUN_04",fast))
			for tick in hz*10:
				m.step()
				if m.clock.result: break
			check(m.fail=="OBSTACLE" and m.obstacles.contact.ids==["O01"],"missed first")
			var t:=m.clock.elapsed
			m.step()
			check(m.clock.elapsed==t and m.clock.result.progress<1,"result once")
			print("impact ",fast," ",hz," ",t)
	Engine.physics_ticks_per_second=60

func windows(fast:bool):
	var course:=Sim.route("RUN_04",fast)
	var base:=Sim.new(COURSE,fast,course)
	var seen:={}
	for o in base.obstacles.items:
		var key:String=o.type+"@"+str(roundi(rad_to_deg(o.angle)))
		if seen.has(key): continue
		seen[key]=true
		var best:=0
		var run:=0
		var latest:=INF
		for n in range(1,76):
			var m:=Sim.new(COURSE,fast,course)
			m.clock.elapsed=0
			m.x=o.x-n*m.speed/60
			m.part=course.index(m.x)
			m.y=course.parts[m.part].height(m.x)
			m.angle=course.parts[m.part].angle(m.x)
			m.press()
			for j in 110:
				m.step()
				if m.fail or m.x>o.right+31: break
			if not m.fail and m.x>o.right+30:
				latest=minf(latest,n/60.0)
				run+=1
				best=maxi(best,run)
			else: run=0
		var lead:float=(1344*COURSE.base_view+o.x-o.left)/base.speed-latest
		print("window ",fast," ",key," ",(best-1)/60.0," notice ",lead)
		check(best>=31 and lead>=1.5,"single margin "+key)

func double_windows(fast:bool):
	var field:=Sim.route("RUN_05",fast)
	var base:=Sim.new(COURSE,fast,field)
	for kind in ["choice","chain"]:
		var group=base.obstacles.items.filter(func(o):return o.kind==kind)
		var first:Dictionary=group.front()
		var last:Dictionary=group.filter(func(o):return o.group==first.group).back()
		for test_second in [false,true]:
			var best:=0
			var run:=0
			var start:=0
			var finish:=0
			for n in range(1,73):
				var m:=Sim.new(COURSE,fast,field)
				m.clock.elapsed=0
				m.x=first.x-m.speed*(.42 if test_second else n/60.0)
				m.press()
				var second:int=n if test_second else 51
				var ok:=true
				for j in 170:
					if j==second and (not m.air or not m.press()):
						ok=false
						break
					m.step()
					if m.fail or m.x>last.right+31: break
				if ok and not m.fail and m.counts[1]==1 and m.x>last.right+30:
					run+=1
					if run>best:
						best=run
						start=n-run+1
						finish=n
				else: run=0
			print("window ",fast," ",kind," second ",test_second," ",(best-1)/60.0," range ",start,"..",finish)
			check(best>=31,"double margin "+kind)

func _initialize():
	double_windows(false)
	double_windows(true)
	boundary()
	geometry()
	windows(false)
	windows(true)
	for fast in [false,true]:
		play("RUN_04",fast,false)
		play("RUN_05",fast,false)
		play("RUN_05",fast,true)
	print("OBSTACLES ",checks," FAILED ",errors)
	quit(1 if errors else 0)
