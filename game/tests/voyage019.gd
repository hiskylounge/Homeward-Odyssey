extends SceneTree
## Exercise the live view controller and the real fixed-step courses.
const Game=preload("res://campaign/voyage019/bridge.gd")
const V=preload("res://campaign/voyage019/voyage.gd")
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
	expect(b.overflow.is_empty(),[tag,b.overflow])
	b.overflow.clear()

func validate():
	var r=b.store.restore(b.store.slot(b.store.active))
	expect(not r.is_empty() and not b.unsafe,"slot %s %s"%[b.m.id,b.m.phase])
	if not r.is_empty():
		expect(JSON.stringify(r.game.s)==JSON.stringify(b.m.s),"replay")
		saves+=1

func choose(n):
	frames(47)
	tap(KEY_1+n)

func live(profile):
	b=Game.new()
	b.save_root=folder+"/"+str(profile)
	var wanted=[[7,17,2,31,9,21],[4,20,14,32,5,15],[7,17,1,29,9,21]][profile/3%3]
	if profile in [11,12]: wanted=[4,20,1,32,5,15]
	if profile==9: wanted=[7,17,2,31,9,21]
	var choice=profile%3
	b.fixed_seed=profile+182
	while wanted[2] not in V.new(b.fixed_seed).s.chart[2] or wanted[3] not in V.new(b.fixed_seed).s.chart[3]: b.fixed_seed+=1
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
			"intro","rescue","chair","port","lab": choose(2 if profile>=11 and p=="lab" else 1 if (profile==1 and p!="intro") or (profile>=11 and p in ["port","rescue"]) else 0)
			"gear": choose(2 if profile>=11 else profile%3)
			"knock":
				frames(40)
				tap(KEY_SPACE)
			"retry":
				choose(2 if m.is_ring and profile==10 and s.tries==2 else 1 if s.tries>=2 else 0)
			"route":
				trace.append("route")
				route_count+=1
				expect(m.offers.size()==2 and m.offers[0]!=m.offers[1] and b.course==null,"two destinations")
				expect(b.page[2]==[V.CHART[m.offers[0]][0],V.CHART[m.offers[1]][0]],"names only")
				var selected=m.offers.find(wanted[s.leg-1])
				expect(selected>=0,"seed")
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
				if s.transit:
					var destination=m.event
					var state=s.transit
					frames(71)
					await capture(state+str(s.gear))
					tap(KEY_J)
					var still=b.transition
					frames(127)
					expect(b.layer=="journal" and still==b.transition,"paused interruption")
					tap(KEY_J)
					frames(ceil(b.warp_seconds()*60)-69)
					expect(m.event==destination and m.phase in ["warp","action","arrival","lab"],"course locked")
					continue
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
				frames(ceili(b.warp_seconds()*60)-52)
				expect(m.phase==("warp" if s.planned else "arrival"),"arrival before signal")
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
				var skip=(profile>=11 and s.leg==2) or profile==10 or (profile==9 and s.leg in [1,5])
				var method=(0 if profile==9 else profile%2) if m.story.ways else 0
				if profile>=11: method=1 if s.leg==5 else 0
				tap(KEY_R)
				expect(b.reading and b.page[1]==m.story.intro,"source intro")
				await capture("intro-source"+str(m.event))
				tap(KEY_R)
				choose(b.page[2].size()-1 if skip else method)
			"approach":
				await capture("approach"+str(m.event))
				choose(0 if profile==9 else profile%2)
			"action":
				var c=b.course
				var fail=s.tries<2 and ((profile==2 and s.leg==0) or (profile in [7,10] and m.is_ring))
				var was_ring=m.is_ring
				if was_ring: expect(s.leg in [4,5] and s.visits==s.leg-1,"ring only in transit")
				var jump=0
				var cooldown=0
				for n in 1610:
					if b.course!=c: break
					if n==38: await capture("ready-"+c.mode)
					if n==43 and was_ring: await capture("aid"+str(profile))
					if m.event==4 and c.mode=="RUN" and c.jumps==1 and c.time>4.84 and c.time<4.96: await capture("double")
					if not fail and b.warmup<=0.:
						if c.mode=="RUN":
							if jump<c.rocks.size() and c.time>=c.rocks[jump][0]-(.80 if m.event==4 and jump==1 else .54 if m.event==5 else .44):
								tap(KEY_SPACE)
								jump+=1
							if m.event==4 and c.jumps==1 and c.time>=5.02 and c.time<5.25: tap(KEY_SPACE)
						else:
							cooldown-=1
							if c.y>c.target+44 and cooldown<=0 and not (profile==11 and was_ring and not c.spent):
								tap(KEY_SPACE)
								cooldown=12
					frames(1)
					if profile==11 and was_ring and c.spent and c.protected_time>.68: await capture("cell")
					if n==191: await capture("belt"+str(profile) if was_ring else "mode-"+c.mode+str(m.event))
				expect(c!=b.course,"exit action")
				expect(fail or m.phase!="retry",["unexpected miss",profile,m.event,c.time,c.y,c.target,c.radius])
				if bad>=4: break
				if was_ring and not fail: expect(m.phase=="warp" and s.transit=="resume","back to same flight")
			"decision":
				await capture("decision"+str(m.event))
				tap(KEY_R)
				expect(b.reading and b.page[2][0]==m.story.choices[0].label,"source options")
				await capture("source"+str(m.event))
				tap(KEY_R)
				frames(8)
				tap(KEY_ENTER)
				click(Vector2(550,765))
				frames(31)
				tap(KEY_SPACE)
				expect(m.phase=="decision","no spillover")
				frames(5)
				var pick=0 if b.page[2].size()==1 else choice
				if profile==9: pick=1 if m.event==17 else 0
				if profile>=11: pick=[1,-1,0,0,0,2][s.leg-1]
				tap(KEY_1+pick)
				expect(m.phase=="result" and s.answer==pick,"result")
			"result":
				tap(KEY_1)
				expect(m.phase=="result","no result skip")
				frames(108)
				await capture("out"+str(m.event)+"-"+str(s.answer))
				tap(KEY_J)
				await capture("journal"+str(m.event)+"-"+str(s.answer))
				tap(KEY_J)
				choose(0)
			_:
				expect(false,p)
				break
		if before==m.tape.size():
			expect(false,"no command in "+p)
			break
	expect(m.phase=="finish" and s.visits==6,"six visits")
	expect(",".join(trace)==("route,warp,arrival,signal,".repeat(6)).trim_suffix(","),"concept sequence")
	expect(s.interruptions.size()==2 and s.interruptions[0].leg in [2,3] and s.interruptions[1].leg in [4,5] and s.interruptions[1].leg-s.interruptions[0].leg>1,"both interruptions")
	if profile==10: expect(s.history.all(func(h):return h.result=="pass") and s.interruptions.back().detour,"bypass")
	if profile==9: expect(s.history.map(func(h):return h.result)==["pass","B","A","A","pass","A"],"PD test")
	if profile>=11:
		expect(s.history.map(func(h):return h.result)==["B","pass","A","A","A","C"],"PD v18")
		expect(s.blocked==(1 if profile==11 else 0) and s.drop and s.applied[0].source=="보정","PD events")
		await capture("pd"+str(profile))
	print("ROUTE ",profile," ",s.history.map(func(r):return [r.event,r.result,r.modes])," ",s.v)
	if m.phase=="finish":
		var calls=b.store.times.filter(func(r):return r.get("transit") in ["ring","storm"] and r.state=="action")
		expect(calls.size()>=1 and calls[0].has("presses"),"control log")
		choose(0)
		tap(KEY_LEFT)
		await capture("journal")
		tap(KEY_J)
		choose(1)
		expect(b.layer=="home","home")
		frames(34)
		tap(KEY_ENTER)
		expect(b.m.phase=="finish" and b.layer=="play","review")
	if visual:
		b.fx.stop()
		for sp in b.speakers: sp.stop()
		await create_timer(.14).timeout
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
	var endings={}
	var seen={}
	var weather={}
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
		if n>=12: continue
		for mask in 64:
			var sim=prefix(n,n%3)
			for leg in 6:
				var i=(mask>>leg)&1
				var chosen=sim.offers[i]
				var ok=sim.push(i) and sim.push(V.ARRIVE)
				if sim.phase=="warp":
					weather[sim.s.transit]=true
					expect(sim.push(V.ARRIVE),"encounter")
					if sim.phase=="action":
						expect(sim.is_ring and sim.push(V.CLEAR),"pass")
					expect(sim.s.transit=="resume" and sim.push(V.ARRIVE),"resume")
				expect(sim.phase=="arrival","destination")
				ok=ok and sim.push(V.RECEIVE)
				expect(ok and sim.event==chosen and sim.phase=="signal","right planet")
				var skip=mask%5==0
				if not sim.story.ways: sim.push(1 if skip else 0)
				var path=-1
				if sim.phase=="signal" and sim.story.ways:
					path=2 if skip else (n+mask)%3
					sim.push(path)
					var kind={"행성런":"RUN","플래피":"FLAPPY"}.get(sim.story.ways[path].tag,"") if path<2 else ""
					if kind:
						seen[sim.code+str(path)]=true
						expect(sim.phase=="action" and sim.mode==kind,"optional mode")
						sim.push(V.CLEAR)
					elif path<2: expect(sim.phase=="decision","remote")
					else: skip=true
				if sim.phase=="decision":
					var choice=(n+mask/3+leg)%sim.story.choices.size()
					var record_text=sim.story.choices[choice]
					sim.original=true
					expect(sim.page()[2][choice]==record_text.label,"verbatim")
					sim.original=false
					expect(sim.push(choice) and sim.phase=="result" and sim.page()[1]==record_text.after,"resolution")
					expect(sim.s.book.back().body==record_text.log,"log")
					endings[sim.code+str(choice)]=true
					expect(sim.push(0),"return to cockpit")
				covered[chosen]=true
				var record=sim.s.history.back()
				expect(sim.s.visits==leg+1 and record.place==chosen and record.leg==leg+1,"one arrival, one visit")
				if skip: expect(record.result=="pass" and not record.modes and (chosen!=7 or not sim.s.cargo),"no reward on pass")
				if sim.s.transit=="lab_run": expect(sim.push(V.ARRIVE),"last repair")
				if sim.phase in ["chair","port","lab"]: sim.push(0)
			expect(sim.phase=="finish" and sim.s.visits==6,"finish")
	expect(weather.size()==4,weather)
	print("TRANSIT ",weather)
	expect(covered.size()==14 and endings.size()==36 and seen.size()==10,["destinations",covered.size(),endings.size(),seen.size()])
	print("TEXT ",endings.size()," MODE PATHS ",seen.size())
	for gear in 3:
		for way in 2:
			for reward in 3:
				var m=prefix(9,gear)
				m.push(m.offers.find(7))
				for cmd in [V.ARRIVE,V.RECEIVE,way,V.MISS]:
					expect(m.push(cmd),"failed rescue")
				expect(m.phase=="retry" and not m.s.cargo and not m.s.visits,"no reward before success")
				expect(m.push(1) and m.phase=="approach","switch")
				expect(m.push(1-way) and m.push(V.CLEAR) and m.phase=="decision","other course")
				expect(not m.s.cargo and m.push(reward) and m.support==(reward<2),"support")
	var path=folder+"/damage"
	var store=Save.new(path,V,19)
	var travel=prefix(0,2)
	expect(store.save_game(travel) and travel.push(1) and store.save_game(travel),"two generations")
	var restored=Save.new(path,V,19).load_game()
	expect(restored.phase=="warp" and restored.event==travel.event,"resume to same planet")
	expect(not Save.new(path,V,18).load_game(),"save isolation")
	var f=FileAccess.open(store.slot(store.active),FileAccess.WRITE)
	f.store_string("corrupt")
	f.close()
	var fallback=Save.new(path,V,19)
	expect(fallback.load_game().phase=="route" and fallback.notice!="","rollback")
	print("AUDIT seeds 512   runs 768   distinct places ",covered.size(),"   ordered pairs ",pairs.size())


func paired():
	var seed_id=0
	while 1 not in V.new(seed_id).s.chart[2]: seed_id+=1
	for branch in 3:
		var m=prefix(seed_id,2)
		for wanted in [4,20,1,32,5]:
			expect(m.push(m.offers.find(wanted)) and m.push(V.ARRIVE),"paired")
			if m.s.transit=="echo":
				m.push(V.ARRIVE)
				m.push(V.ARRIVE)
			if m.s.transit=="ring":
				m.push(V.ARRIVE)
				break
			m.push(V.RECEIVE)
			match wanted:
				4:
					m.push(0)
					m.push(V.CLEAR)
					m.push(1)
					m.push(0)
				20:
					m.push(1)
					m.push(0)
				1:
					m.push(0)
					var reef=Game.Stage19.new(m)
					expect(reef.radius==152,"calibration")
					m.push(V.CLEAR)
					m.push(branch)
					m.push(0)
				32:
					expect(m.s.drive_delay==(1.25 if branch==1 else 0.),"delayed")
					for k in [0,0,0,1]: m.push(k)
		expect(m.is_ring,"identical hazards")
		if not m.is_ring: continue
		var c=Game.Stage19.new(m)
		c.start()
		for k in 125:
			c.tick(1./60,false)
			if c.spent and m.s.hull: expect(m.push(V.SHIELD) and not m.push(V.SHIELD),"block once")
		expect(c.spent==(branch==0) and (c.result=="wreck")==(branch!=0),"counterfactual")
		expect(c.radius==[142,160,142][branch],"guides")
		print("PAIRED ",branch," radius ",c.radius," spent ",c.spent," result ",c.result)

func run():
	folder="user://voyage019_qa/"+str(randi())
	visual=DisplayServer.get_name()!="headless" and output!=""
	if visual: DirAccess.make_dir_recursive_absolute(output)
	audit()
	paired()
	for i in 3:
		b=Game.new()
		b.save_root=folder+"/fresh"+str(i)
		root.add_child(b)
		b.begin()
		expect(1 in b.m.s.chart[2] and 2 in b.m.s.chart[2] and 32 in b.m.s.chart[3] and 31 in b.m.s.chart[3],"first voyage comparison")
		root.remove_child(b)
		b.free()
	for j in 13:
		await live(j)
		if bad>8: break
	await create_timer(.3).timeout
	print("QA ",checks," assertions / ",bad," failed / ",saves," restores / ",states.size()," states / ",shots.size()," frames / ",route_count," departures")
	quit(1 if bad else 0)
