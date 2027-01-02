extends SceneTree
## Exercise the live view controller and the real fixed-step courses.
const Game=preload("res://campaign/voyage17/bridge.gd")
const V=preload("res://campaign/voyage17/voyage.gd")
const Save=preload("res://campaign/voyage18/storage.gd")
var b
var bad=0
var checks=0
var saves=0
var shots={}
var folder
var output=OS.get_environment("CAPTURE_DIR")
var visual=false
var states={}
var route_count=0

func _initialize():
	call_deferred("run")

func expect(test,context):
	checks+=1
	if not test:
		bad+=1
		if bad<14: printerr("FAIL ",context)

func tap(code):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.pressed=true
	b._input(ev)
	ev.pressed=false
	b._input(ev)

func click(point):
	var ev=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=point
	ev.pressed=true
	b._input(ev)
	ev.pressed=false
	b._input(ev)

func frames(n):
	for i in n: b._process(1./60)

func capture(tag):
	if not visual or tag in shots: return
	shots[tag]=true
	b.window_frame()
	b.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(output.path_join(tag+".png"))==OK,tag)
	expect(b.overflow.is_empty(),b.overflow)

func validate():
	var r=b.store.restore(b.store.slot(b.store.active))
	expect(not r.is_empty() and not b.unsafe,"slot %s %s"%[b.m.id,b.m.phase])
	if not r.is_empty():
		expect(JSON.stringify(r.game.s)==JSON.stringify(b.m.s),"replay")
		saves+=1

func choose(n):
	frames(37)
	tap(KEY_1+n)

func live(profile):
	b=Game.new()
	b.save_root=folder+"/"+str(profile)
	b.fixed_seed=profile+182
	if profile>=4:
		while (1 if profile==4 else 2) not in V.new(b.fixed_seed).s.chart[2]: b.fixed_seed+=1
	root.add_child(b)
	b.set_process(false)
	b.quiet=profile!=1
	frames(32)
	await capture("home"+str(profile))
	if visual: click(Vector2(721,824))
	else: tap(KEY_ENTER)
	if not b.m:
		expect(false,"Start")
		return
	var m=b.m
	var s=m.s
	var wanted=[[7,17,14,32,9,15],[4,20,1,31,5,21],[7,17,2,29,9,15],[4,20,14,31,5,21],[4,17,1,29,5,21],[7,20,2,32,9,15]]
	var trace=[]
	for steps in 100:
		var p=m.phase
		var label="%d-%s"%[s.leg,p]
		var before=m.tape.size()
		if not m.mode: expect(b.window.visible and not b.course,"return to bridge")
		else: expect(not b.window.visible and b.course!=null,"action respects choice")
		states[p]=true
		validate()
		if p in ["intro","gear","rescue","knock","retry","finish","chair","port","lab"]: await capture(label)
		match p:
			"finish":
				break
			"intro","rescue","chair","port","lab": choose(1 if profile==1 and p!="intro" else 0)
			"gear": choose([1,0,2,1,0,2][profile])
			"knock":
				frames(40)
				tap(KEY_SPACE)
			"retry":
				choose(1 if s.tries>=2 else 0)
			"route":
				trace.append("route")
				route_count+=1
				expect(m.offers.size()==2 and m.offers[0]!=m.offers[1] and b.course==null,"two destinations")
				expect(b.page[2]==[V.CHART[m.offers[0]][0],V.CHART[m.offers[1]][0]],"names only")
				var selected=m.offers.find(wanted[profile][s.leg-1])
				if selected<0: selected=profile%2
				var planet=m.offers[selected]
				var before_gear=s.gear
				frames(41)
				await capture(label+"-"+str(profile))
				if s.leg==1:
					tap(KEY_SPACE)
					expect(m.phase=="route","Space cannot select a planet")
				if visual and profile==0: click(Vector2(703,737+130*selected))
				else: tap(KEY_1+selected)
				expect(m.phase=="warp" and m.event==planet and m.s.gear==before_gear,"destination locked")
			"warp":
				trace.append("warp")
				frames(54)
				await capture("warp")
				tap(KEY_1)
				tap(KEY_SPACE)
				expect(b.course==null and m.phase=="warp" and b.page[2].is_empty(),"automatic warp")
				if s.leg==1:
					tap(KEY_ESCAPE)
					var still=b.transition
					frames(120)
					expect(b.transition==still and b.layer=="pause","paused jump")
					tap(KEY_ESCAPE)
				frames(60)
				expect(m.phase=="arrival","arrival before signal")
			"arrival":
				trace.append("arrival")
				await capture("arrival"+str(m.event))
				click(Vector2(602,825))
				expect(b.course==null and m.phase=="arrival","no arrival action")
				frames(73)
				expect(m.phase=="signal","signal only after arrival")
			"signal":
				trace.append("signal")
				await capture("signal"+str(m.event))
				expect(not b.course and s.visits==s.leg-1,"waiting for response")
				choose(1 if profile==3 else 0)
			"approach":
				await capture("approach"+str(m.event))
				choose(1 if profile==1 or (profile==2 and s.leg!=5) or (profile==5 and s.leg==5) else 0)
			"action":
				var c=b.course
				var fail=profile==2 and s.leg==0 and s.tries<2
				var jump=0
				var cooldown=0
				for n in 1610:
					if b.course!=c: break
					if n==38: await capture("ready-"+c.mode)
					if not fail and b.warmup<=0.:
						if c.mode=="RUN":
							if jump<c.rocks.size() and c.time>=c.rocks[jump][0]-.44:
								tap(KEY_SPACE)
								jump+=1
						else:
							cooldown-=1
							if c.y>c.target+44 and cooldown<=0:
								tap(KEY_SPACE)
								cooldown=12
					frames(1)
					if n==191: await capture("mode-"+c.mode+str(m.event))
				expect(c!=b.course,"exit action")
				expect(fail or m.phase!="retry",["unexpected miss",m.event,c.time,c.y])
				if bad>=4: break
			"decision":
				await capture("decision"+str(m.event))
				frames(8)
				tap(KEY_ENTER)
				click(Vector2(550,765))
				frames(31)
				tap(KEY_SPACE)
				expect(m.phase=="decision","no spillover")
				tap(KEY_1+(1 if profile==5 else profile%3))
			_:
				expect(false,p)
				break
		if before==m.tape.size():
			expect(false,"no command in "+p)
			break
	expect(m.phase=="finish" and s.visits==6,"six visits")
	expect(",".join(trace)==("route,warp,arrival,signal,".repeat(6)).trim_suffix(","),"concept sequence")
	if profile==5: expect(s.assisted and s.cargo=="B","map")
	if profile==3: expect(s.history.all(func(h): return h.result=="pass" and not h.modes),"pass")
	if profile==0: expect(s.assisted and s.cargo=="A","cargo")
	if profile==2: expect(not s.assisted and s.cargo=="C","no free map")
	print("ROUTE ",profile," ",s.history.map(func(r):return [r.event,r.result,r.modes])," ",s.v)
	if m.phase=="finish":
		choose(0)
		tap(KEY_LEFT)
		await capture("journal")
		tap(KEY_J)
		choose(1)
		expect(b.layer=="home","home")
		frames(34)
		tap(KEY_ENTER)
		expect(b.m.phase=="finish" and b.layer=="play","review")
	root.remove_child(b)
	b.free()

func prefix(seed_num,gear):
	var game=V.new(seed_num,"test")
	for cmd in [0,V.CLEAR,0,0,1,gear]:
		if not game.push(cmd): expect(false,"prologue")
	return game

func audit():
	var covered={}
	var pairs={}
	for n in 512:
		var game=prefix(n,n%3)
		var all_places=[]
		var other=prefix(n,n%3)
		expect(game.s.chart==other.s.chart,"same seed")
		for leg in 6:
			var set_pair=game.s.chart[leg]
			all_places.append_array(set_pair)
			pairs[str(set_pair)]=true
			if leg==0:
				expect(game.push(0) and other.push(1),"either route")
				expect(game.event!=other.event and game.phase=="warp" and other.phase=="warp","change world")
				expect(not game.push(V.RECEIVE) and not game.push(1),"no event before arrival")
				expect(game.push(V.ARRIVE) and other.push(V.ARRIVE),"land")
				expect(not game.push(0) and game.phase=="arrival","no answer at arrival")
				expect(game.push(V.RECEIVE) and other.push(V.RECEIVE) and game.page()[1]!=other.page()[1],"different first events")
		var unique={}
		for p in all_places: unique[p]=true
		expect(unique.size()==12,"duplicate planet")
		if n>=4: continue
		for mask in 64:
			var sim=prefix(n,n%3)
			for leg in 6:
				var i=(mask>>leg)&1
				var chosen=sim.offers[i]
				var ok=sim.push(i) and sim.push(V.ARRIVE) and sim.push(V.RECEIVE)
				expect(ok and sim.event==chosen and sim.phase=="signal","right planet")
				var skip=mask%5==0
				sim.push(1 if skip else 0)
				var path=-1
				if sim.phase=="approach":
					path=(n+mask)%3
					sim.push(path)
					if path<2 and V.ACTIONS[chosen][2][path]:
						expect(sim.phase=="action" and sim.mode==V.ACTIONS[chosen][2][path],"optional mode")
						sim.push(V.CLEAR)
					elif path<2: expect(sim.phase=="decision","remote")
					else: skip=true
				if sim.phase=="decision":
					var choice=(n+mask+leg)%3
					sim.push(choice)
				covered[chosen]=true
				var record=sim.s.history.back()
				expect(sim.s.visits==leg+1 and record.place==chosen and record.leg==leg+1,"one arrival, one visit")
				if skip: expect(record.result=="pass" and not record.modes and (chosen!=7 or not sim.s.cargo),"no reward on pass")
				if sim.phase in ["chair","port","lab"]: sim.push(0)
			expect(sim.phase=="finish" and sim.s.visits==6,"finish")
	expect(covered.size()==14,"destinations")
	for gear in 3:
		for way in 2:
			for reward in 3:
				var m=prefix(9,gear)
				m.push(m.offers.find(7))
				for cmd in [V.ARRIVE,V.RECEIVE,0,way,V.MISS]:
					expect(m.push(cmd),"failed rescue")
				expect(m.phase=="retry" and not m.s.cargo and not m.s.visits,"no reward before success")
				expect(m.push(1) and m.phase=="approach","switch")
				expect(m.push(1-way) and m.push(V.CLEAR) and m.phase=="decision","other course")
				expect(not m.s.cargo and m.push(reward) and m.support==(reward<2),"support")
	var path=folder+"/damage"
	var store=Save.new(path,V,17)
	var travel=prefix(0,2)
	expect(store.save_game(travel) and travel.push(1) and store.save_game(travel),"two generations")
	var restored=Save.new(path,V,17).load_game()
	expect(restored.phase=="warp" and restored.event==travel.event,"resume to same planet")
	expect(not Save.new(path,V,16).load_game(),"save isolation")
	var f=FileAccess.open(store.slot(store.active),FileAccess.WRITE)
	f.store_string("corrupt")
	f.close()
	var fallback=Save.new(path,V,17)
	expect(fallback.load_game().phase=="route" and fallback.notice!="","rollback")
	print("AUDIT seeds 512   runs 256   distinct places ",covered.size(),"   ordered pairs ",pairs.size())


func run():
	folder="user://voyage17_qa/"+str(randi())
	visual=DisplayServer.get_name()!="headless" and output!=""
	if visual: DirAccess.make_dir_recursive_absolute(output)
	audit()
	for j in 6:
		await live(j)
		if bad>8: break
	print("QA ",checks," assertions / ",bad," failed / ",saves," restores / ",states.size()," states / ",shots.size()," frames / ",route_count," departures")
	quit(1 if bad else 0)
