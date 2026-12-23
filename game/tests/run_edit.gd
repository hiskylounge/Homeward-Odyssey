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
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Run145_"+label+".png")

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

func click(action):
	for b in ui.buttons:
		if b[1]==action:
			tap(b[0].get_center())
			tap(b[0].get_center(),false)
			return
	check(false,action)

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or DisplayServer.get_name()=="headless": quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	for fast in [false,true]:
		ui.open_data(ui.template(0,1,fast))
		await snap("")
		click("tool4")
		await snap("")
		check(ui.tools[ui.tool]=="별똥별" and ui.model.skyfall!=null,"weather active")
		click("plus1")
		await snap("weather")
		check(ui.d.caps.normal==2,"weather property")
		var edits=ui.undo.size()
		place(500,0)
		check(ui.undo.size()==edits and ui.tool==4,"no accidental edits")
		for section in [0,1,11,0]:
			ui.section=section
			await snap("")
			for action in ["tool1","tool2"]:
				click(action)
				var x=section*ui.span+900
				place(x,180)
				await snap("")
				check(ui.d.strips.size()==2,"place in section "+str(section))
				click("tool0")
				place(x,180 if action=="tool1" else 0)
				await snap("")
				click("delete")
				await snap("")
				check(ui.d.strips.size()==1 and ui.run_length==ui.total,"delete "+action)
		ui.d.strips=[[1100,0,0,0,0]]
		ui.open_data(ui.d.duplicate(true))
		ui.section=4
		await snap("")
		click("tool2")
		place(4*ui.span+600,0)
		await snap("")
		check(ui.run_length>=ui.total,"old map extension")
		click("tool1")
		place(4*ui.span+1600,300)
		await snap("")
		check(ui.d.strips.size()==4,"second tool")
		check(ui.save(),"save")
		ui.open_data(ui.read(ui.Catalog.variant(ui.group,fast)),ui.group)
		check(ui.d.caps.normal==2 and ui.run_length>=ui.total,"reopen")
		ui.d.strips=[[2000,20,-20,0,0],[98000,0,0,0,0]]
		ui.rebuild()
		await snap("")
		click("tool2")
		place(800,0)
		await snap("")
		click("delete")
		await snap("")
		check(ui.d.strips.size()==2 and ui.d.strips[0][2]==-20,"restore curve")
		click("undo")
		check(ui.d.strips.size()==3,"undo")
	print("RUN EDIT ERRORS ",errors)
	quit(errors)
