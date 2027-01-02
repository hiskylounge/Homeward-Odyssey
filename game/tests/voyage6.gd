extends SceneTree
## Scripted controller and window smoke test. All writes go to a unique QA slot.
const Game=preload("res://campaign/voyage6/bridge.gd")
const V=preload("res://campaign/voyage6/voyage.gd")
const H=preload("res://campaign/voyage6/helm.gd")
const Save=preload("res://campaign/voyage18/storage.gd")
var b
var bad=0
var checks=0
var saves=0
var shots={}
var folder
var output=OS.get_environment("CAPTURE_DIR")
var visual=false
var seen={}

func _initialize():
	call_deferred("run")

func expect(test,context):
	checks+=1
	if not test:
		bad+=1
		if bad<14: printerr("FAIL ",context)

func send(code,pressed=true):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.pressed=pressed
	b._input(ev)

func tap(code):
	send(code)
	send(code,false)

func mouse(point,pressed):
	var ev=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=point
	ev.pressed=pressed
	b._input(ev)

func wait_frames(n):
	for i in n: b._process(1./60)

func capture(tag):
	if not visual or tag in shots: return
	shots[tag]=true
	b.sky_frame()
	b.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(output.path_join(tag+".png"))==OK,tag)
	expect(b.overflow.is_empty(),b.overflow)

func press(i):
	wait_frames(38)
	tap(KEY_1+i)

func validate():
	var r=b.store.restore(b.store.slot(b.store.active))
	expect(not r.is_empty() and not b.unsafe,"slot %s %s"%[b.m.id,b.m.phase])
	if not r.is_empty():
		expect(JSON.stringify(r.game.s)==JSON.stringify(b.m.s),"replay")
		saves+=1

func walk(profile):
	b=Game.new()
	b.save_root=folder+"/"+str(profile)
	root.add_child(b)
	b.set_process(false)
	b.quiet=profile!=2
	wait_frames(32)
	await capture("00-start"+("" if profile==0 else str(profile)))
	if visual:
		mouse(Vector2(405,784),true)
		mouse(Vector2(405,784),false)
	else: tap(KEY_ENTER)
	if not b.m:
		expect(false,"start")
		return
	var protected=0
	var last=""
	var n=0
	var passed=false
	for frame in 420:
		var m=b.m
		var s=m.s
		var step=m.phase
		var key=str(s.leg)+"-"+step
		if key!=last:
			validate()
			last=key
			seen[key]=true
			if ["intro","gear","rescue","chair","cargo","farmer","silence","finish","pirate","stone","knock","guard","retry"].has(step): await capture(key)
			if step in V.ORBIT: await capture("arrival-"+str(s.leg)+("-upper" if s.outer else ""))
			if step in ["cargo","stone","guard","rescue","silence","pirate","farmer"]:
				wait_frames(12)
				tap(KEY_SPACE)
				tap(KEY_ENTER)
				mouse(Vector2(364,890),true)
				mouse(Vector2(364,890),false)
				expect(m.phase==step,"premature choice "+step)
				wait_frames(30)
				tap(KEY_SPACE)
				expect(m.phase==step,"Space answered "+step)
				protected+=1
		if step=="finish":
			passed=true
			break
		if b.course:
			var c=b.course
			var jump=0
			var fail=profile==2 and step=="wreck" and s.tries<2
			for t in 1400:
				if b.course!=c: break
				if not fail and jump<c.rocks.size() and c.time>=c.rocks[jump][0]-.44:
					tap(KEY_SPACE)
					jump+=1
				wait_frames(1)
				if t==134: await capture("run-"+step)
			expect(b.course!=c,"run stuck")
		elif step in V.ORBIT:
			wait_frames(35)
			if profile==3:
				if s.leg==1:
					send(KEY_RIGHT)
					for k in 320:
						if m.s.leg!=1: break
						wait_frames(1)
					send(KEY_RIGHT,false)
					expect(m.s.leg==2,"physical bypass")
				else: tap(KEY_X)
			elif s.leg==4:
				if profile!=1 and not s.echo: tap(KEY_E)
				else: tap(KEY_X)
			elif s.leg==6 and s.outer and not s.examined: tap(KEY_Q if profile==2 else KEY_E)
			elif (s.leg==1 and profile==1) or (s.leg==5 and profile==1) or (s.leg==3 and s.gear==0): tap(KEY_Q)
			else: tap(KEY_E)
		elif b.helm:
			var h=b.helm
			var left=m.tape.size()
			var arrived=false
			if step=="lab":
				wait_frames(80)
				await capture("outcome-"+str(profile))
			if step=="flight" and s.leg==1:
				wait_frames(55)
				expect(m.phase=="flight" and h.p==Vector2.ZERO,"idle no travel")
				tap(KEY_E)
				expect(m.phase=="flight","no event before arrival")
				mouse(Vector2(1301,420),true)
				wait_frames(36)
				mouse(Vector2(1301,420),false)
				expect(h.p.x>45,"mouse")
				tap(KEY_ESCAPE)
				var old_pos=h.p
				wait_frames(35)
				expect(h.p==old_pos,"pause")
				tap(KEY_ESCAPE)
			for t in 1700:
				if m.tape.size()!=left:
					arrived=true
					break
				var dest=h.actual_goal()
				if step=="flight" and s.leg==6:
					var high=profile in [1,2]
					dest=h.end+Vector2(-145,-310 if high else 347)
				var delta=dest-h.p
				for pair in [[KEY_RIGHT,delta.x>40],[KEY_LEFT,delta.x< -40],[KEY_UP,delta.y< -38],[KEY_DOWN,delta.y>38]]:
					if b.keys.has(pair[0])!=pair[1]: send(pair[0],pair[1])
				wait_frames(1)
				if t==70 or (t==28 and step in ["scan","hook","trace","pull","divert"]): await capture("helm-"+key)
				if s.leg==6 and step=="flight" and absf(h.end.x-h.p.x)<1210 and not "split" in shots: await capture("split")
				if step=="flight" and h.p.x>h.end.x-1210 and s.leg==1: await capture("planet1")
			for code in [KEY_UP,KEY_LEFT,KEY_RIGHT,KEY_DOWN]: send(code,false)
			if not arrived:
				expect(false,["stuck",s.leg,step,h.p,h.actual_goal()])
				break
		else:
			match step:
				"intro","knock": press(0)
				"gear": press([1,0,2,1][profile])
				"rescue": press(1 if profile==0 else 0)
				"retry": press(1 if s.tries>=2 else 0)
				"stone": press(2)
				"farmer": press(profile%3)
				"guard": press(profile%2)
				"chair": press(0)
				"cargo": press(profile%3)
				"pirate": press(profile%3)
				"silence": press(1 if profile==0 else profile%3)
				_:
					expect(false,step)
					break
	var end=b.m.s
	expect(passed and end.visits==6 and end.history.size()==6,"six visits")
	expect(end.chair and end.harbor,"anchors")
	if profile==0: expect(end.W and end.bond==1 and end.safe and end.tow=="A" and end.v==[2,0,1,4,3],"player match "+str(end.v))
	if profile==1: expect(end.outer and end.examined and end.tow=="B","investigate")
	if profile==2: expect(end.outer and end.history.back().result=="patrol" and not end.safe,"patrol")
	if profile==3: expect(end.history.filter(func(x):return x.skipped).size()==5 and not end.tow,"pass")
	print("WINDOW ",profile," ",end.visits," ",end.v," ",end.tow," safe=",end.safe," patrol=",end.outer," protected=",protected)
	if passed:
		press(0)
		tap(KEY_LEFT)
		await capture("journal")
		tap(KEY_J)
		press(1)
		expect(b.layer=="home","home")
		wait_frames(34)
		tap(KEY_ENTER)
		b._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		expect(b.m.phase=="finish" and b.layer=="play" and b.store.times.back().input=="close" and not b.unsafe,"review and close")
	root.remove_child(b)
	b.free()

func mechanics():
	for gear in 3:
		for tow in 4:
			var m=V.new()
			var commands=[0,V.REACH,0,0,1,gear,V.ARRIVE,0,V.MISS,1,V.BYPASS,V.ARRIVE,V.BYPASS,V.CHAIR,1,V.ARRIVE]
			for cmd in commands: expect(m.push(cmd),["approach",m.phase,cmd])
			expect((m.encounter()[2]!="")==(gear==0),"translator")
			if gear!=0: expect(not m.push(1),"radio without translator")
			for cmd in [V.BYPASS,V.ARRIVE,V.BYPASS,V.HARBOR,V.ARRIVE,0,V.REACH]:
				expect(m.push(cmd),["towing",m.phase])
			expect(m.phase=="pull","hook before pulling")
			if tow==3: expect(m.push(V.BYPASS),"abandon")
			else: expect(m.push(V.REACH) and m.push(tow),"cargo")
			expect(m.s.leg==6 and m.has_path()==(tow<2),"safety route")
			var h=H.new(m)
			h.p=Vector2(2366,0)
			expect(is_equal_approx(h.turbulence(),.13 if gear==2 else 1.),"resistor")
			h.p=Vector2(0,369)
			var event=-1
			for i in 900:
				event=h.step(1./60,Vector2.RIGHT,true)
				if event>=0: break
			expect(h.contacts==0 and event==(V.SAFE if tow<2 else V.ARRIVE),"clear corridor")
			if tow<2: expect(m.push(V.SAFE) and not m.push(V.SAFE),"single reply")
			else: expect(not m.push(V.SAFE),"no unearned signal")
			h.p=Vector2(h.end.x-160,0)
			h.velocity=Vector2.ZERO
			for i in 90: h.step(1./60,Vector2.RIGHT)
			for i in 60:
				event=h.step(1./60,Vector2.UP if tow%2 else Vector2.DOWN)
				if event>=0: break
			expect(event==(V.OUTER if tow%2 else V.ARRIVE),"reach above and below")
			expect(m.push(event) and m.push(V.BYPASS) and m.push(V.SILENCE) and m.push(gear),"lab")
			expect(m.s.W==(gear!=2) and m.phase=="finish","record method")
			if tow%2: expect(not "드론" in m.s.news,"no unseen drones")
	var path=folder+"/restore"
	var save=Save.new(path,V,16)
	var model=V.new()
	expect(save.save_game(model) and model.push(0) and save.save_game(model),"two generations")
	expect(not Save.new(path).load_game(),"old reader isolation")
	var broken=FileAccess.open(save.slot(save.active),FileAccess.WRITE)
	broken.store_string("corrupt")
	broken.close()
	var recovered=Save.new(path,V,16)
	expect(recovered.load_game().phase=="intro" and recovered.notice!="","recover previous slot")

func run():
	folder="user://voyage6_qa/"+str(randi())
	visual=DisplayServer.get_name()!="headless" and output!=""
	if visual: DirAccess.make_dir_recursive_absolute(output)
	mechanics()
	for j in 4:
		await walk(j)
		if bad>11: break
	print("QA ",checks," assertions / ",bad," failed / ",saves," restores / ",seen.size()," states / ",shots.size()," frames")
	quit(1 if bad else 0)
