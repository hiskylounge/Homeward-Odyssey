extends SceneTree
var ui
var errors=0
func _init(): run.call_deferred()

func snap(id):
	if DisplayServer.get_name()=="headless": return
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Workshop_"+id+".png")

func check(ok,label):
	if not ok:
		print("FAIL ",label)
		errors+=1

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="": quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	ui.open_data(ui.template(2,7,false))
	await snap("main")
	ui.list_objects()
	ui.selected=ui.layout.waves[0]
	ui.props()
	ui.adjust(ui.params[3],1)
	check(ui.model.hunt.waves.size()==ui.layout.waves.size()+1,"repeat")
	ui.list_objects()
	ui.props()
	ui.adjust(ui.params[2],1)
	check(ui.runtime.normal.waves[0].kind==1,"kind")
	await snap("enemy")
	if DisplayServer.get_name()!="headless":
		await ui.export_maps()
		check(FileAccess.file_exists(ui.group+"/maps/normal/12.png"),"export")
	ui.act("open")
	await snap("library")
	ui.act("close")
	for mode in 3:
		for n in range(1,9 if mode==0 else 13):
			for fast in [false,true]:
				ui.open_data(ui.template(mode,n,fast))
				ui.list_objects()
				ui.props()
				check(ui.model!=null,"model")
				await process_frame
				if n in [1,7,9,12] and not fast:
					ui.launch(true)
					for i in 191: ui._physics_process(0.016)
					await process_frame
					if ui.playing: ui.back()
					else: check(false,"launch")
				if fast: continue
				ui.act("new")
				if mode==0: ui.act("time60")
				for i in range(1,ui.tools.size()):
					ui.act("tool"+str(i))
					if ui.tool: ui.add_at(ui.speed*4,580)
					ui.list_objects()
					ui.props()
					if ui.selected:
						ui.adjust(ui.params[0],1)
						ui.list_objects()
						ui.move_to(ui.speed*4.1,510)
				check(ui.save(),"save")
				var uid=ui.d.uid
				ui.open_data(ui.read(ui.Catalog.variant(ui.group,ui.d.fast_speed)),ui.group)
				check(ui.d.uid==uid,"read")
				ui.list_objects()
				ui.props()
				ui.launch(true)
				await process_frame
				ui.back()
				ui.act("copy")
				check(ui.d.uid!=uid,"copy")
				await process_frame
	for pair in [[0,1],[0,6],[1,2],[1,9],[2,1],[2,7],[2,12]]:
		ui.open_data(ui.template(pair[0],pair[1],false))
		ui.act("finish")
		ui.act("audit")
		print(ui.d.id," ",ui.note)
		ui.section=1
		ui.launch(false)
		if ui.playing: ui.back()
		else: check(false,"section "+ui.d.id)
		await snap(ui.d.id)
	ui.open_data(ui.template(2,7,false))
	ui.list_objects()
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=ui.world(ui.layout.waves[0].at*ui.speed,540,ui.MAP,false)
	ui._input(click)
	check(ui.selected!=null,"mouse pick")
	var move=InputEventMouseMotion.new()
	move.position=Vector2(795,458)
	ui._input(move)
	click.pressed=false
	ui._input(click)
	check(absf(ui.layout.waves[0].at-2.75)<0.1,"mouse drag")
	ui.act("undo")
	check(ui.layout.waves[0].at>3,"undo drag")
	ui.section=2
	ui.local_start()
	check(ui.model.t==10 and ui.model.hunt.cursor==1,"independent flight")
	ui.open_data(ui.template(0,6,false))
	ui.section=3
	ui.local_start()
	ui.advance()
	check(ui.model.now>15,"independent run")
	ui.open_data(ui.template(0,1,false))
	ui.act("finish")
	ui.act("audit")
	ui.launch(true)
	for i in 3900:
		if ui.playing: ui._physics_process(.016)
	check(ui.d.review==3,"run")
	ui.act("approve")
	ui.act("approve")
	check(ui.d.review==4,"approved")
	ui.remember()
	check(ui.d.review==0 and ui.read(ui.Catalog.variant(ui.group,false,true)).review==4,"separate")
	print("WORKSHOP ERRORS ",errors)
	quit(errors)
