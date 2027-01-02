extends SceneTree
var b
var out
var seen=[]
var profile=4
const GEARS=[0,1,1,2,2]
const MAIN=[[0,0,1,0],[1,1,0,1],[0,0,0,0],[1,1,2,1],[0,0,1,0]]
func _initialize():
	call_deferred("run")

func shot(tag):
	if tag in seen: return
	seen.append(tag)
	await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png(out.path_join(tag+".png"))

func key(what):
	b.wait=0.0
	var e=InputEventKey.new()
	e.keycode=what
	e.pressed=true
	b._input(e)
	e.pressed=false
	b._input(e)

func run():
	out=OS.get_environment("CAPTURE_DIR")
	if not out: out=ProjectSettings.globalize_path("user://voyage18_check")
	if OS.has_environment("QA_PROFILE"): profile=clampi(int(OS.get_environment("QA_PROFILE")),0,4)
	DirAccess.make_dir_recursive_absolute(out)
	b=preload("res://campaign/voyage18/bridge.gd").new()
	b.save_root="user://screen_qa/"+str(randi())
	root.add_child(b)
	await shot("start")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=b.regions[0].get_center()
	click.pressed=true
	b.wait=0
	b._input(click)
	click.pressed=false
	b._input(click)
	await shot("opening")
	var path=OS.get_environment("PLAN_DIR")
	if not path: path=ProjectSettings.globalize_path("res://").path_join("../기획/본편 개발 기획")
	var fixture=JSON.parse_string(FileAccess.get_file_as_string(path.path_join("본편_다섯_항해_검증값.json"))).examples[profile]
	for n in 230:
		var m=b.m
		var step=fixture.steps[m.s.cursor]
		if m.phase=="ending": break
		var a=0
		match m.phase:
			"main":
				if m.id in ["P-3","4-4","2-2"]: await shot(m.id)
				if m.id=="P-3": a=GEARS[profile]
				if m.id=="1-2": a=MAIN[profile][1]
				if m.id=="2-2": a=MAIN[profile][2]
				if m.id=="2-3": a=MAIN[profile][3]
				if m.id=="4-4": a=1 if m.can_talk() and not fixture.seekTruce else 0
			"rescue": a=MAIN[profile][0]
			"effect":
				if m.num in [7,9,17]: await shot("event"+str(m.num))
			"route":
				if m.id=="03":
					await shot("signals")
					key(KEY_ENTER)
					key(KEY_ESCAPE)
					if m.phase!="route": printerr("cancel issue")
				a=m.s.offers.find(step.event)
			"site": a=int(step.approach)-1 if step.approach else 0
			"decision":
				if m.id=="07": await shot("summit")
				a="ABC".find(step.choice)
			"course":
				await shot("help"+str(m.s.mode))
				key(KEY_SPACE)
				var c=b.pilot.c
				var j=0
				for frame in 1100:
					if c.result: break
					if c.mode=="RUN" and j<c.rocks.size() and c.rocks[j][0]-c.time<0.44:
						key(KEY_SPACE)
						j+=1
					elif c.mode=="FLAPPY" and c.y>c.target+52 and c.vy>0: key(KEY_SPACE)
					elif c.mode=="SHOOTING": b.held=c.y>c.gun_y()-10
					b._process(1.0/60)
					if frame==65: await shot(c.mode)
				if not c.result or b.m.phase=="retry":
					printerr("course issue ",c.mode,b.m.phase)
					break
				continue
			"truth","pin":
				await shot(m.phase)
			"key":
				key(KEY_J)
				key(KEY_LEFT)
				await shot("book")
				key(KEY_J)
		key(KEY_1+a)
		await process_frame
	await shot("ending")
	print("End ",b.m.s.ending," visits ",b.m.s.visits," ui ",b.layer," overflows ", b.overflow)
	if b.m.s.ending==fixture.ending and not b.overflow and b.m.s.visits==18:
		key(KEY_ENTER)
		await shot("recap")
		key(KEY_ENTER)
		await shot("journal")
		key(KEY_J)
		key(KEY_ESCAPE)
		key(KEY_3)
		print("Returned ",b.layer)
		key(KEY_ENTER)
		if b.layer!="game" or b.m.phase!="ending" or b.overflow:
			quit(1)
			return
		quit(0)
	else: quit(1)
