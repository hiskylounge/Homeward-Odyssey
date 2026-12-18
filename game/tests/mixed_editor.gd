extends SceneTree
var ui
var errors=0
func _init(): run.call_deferred()

func check(ok,what):
	if not ok:
		printerr("FAIL ",what)
		errors+=1

func snap(label):
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Mixed_"+label+".png")

func tap(pos,down=true):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=pos
	ui._input(e)

func pos(x,y):
	return ui.world(x,y,ui.main_rect(),false)

func place(x,y):
	var p=pos(x,y)
	tap(p)
	tap(p,false)

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or DisplayServer.get_name()=="headless": quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	for fast in [false,true]:
		for n in range(1,13):
			ui.open_data(ui.template(2,n,fast))
			check(ui.tools.slice(3)==["미사일","수평","타겟","포식자"],"toolbar")
			if n not in [1,4,7,10,11,12]: continue
			ui.act("new")
			ui.section=1
			await snap("")
			for i in 4:
				var button=ui.buttons.filter(func(b):return b[1]=="tool"+str(i+3))[0][0]
				tap(button.get_center())
				tap(button.get_center(),false)
				place((5.25+i*1.2)*ui.speed,[295,710,440,820][i])
				await snap("")
			check(ui.save(),"save")
			ui.open_data(ui.read(ui.Catalog.variant(ui.group,fast)),ui.group)
			ui.section=1
			check(ui.layout.waves.map(func(w):return int(w.kind))==[0,1,2,3],"reload")
			if n==1 and not fast: await snap("map")
			# Simultaneous entries exercise the four real renderers in one frame.
			for w in ui.layout.waves: w.at=5.25
			ui.layout.interval=0
			ui.rebuild()
			ui.launch(true)
			ui.playing.count=0
			var m=ui.model
			m.t=5.0
			m.press()
			for i in 50: m.advance(1.0/60)
			check(m.hunt.counts==[1,1,1,1],"spawn "+str(n)+str(m.hunt.counts))
			if n==1:
				ui.playing.queue_redraw()
				await snap("all")
			ui.back()
		print("checked speed ",fast)
	print("MIXED ERRORS ",errors)
	quit(errors)
