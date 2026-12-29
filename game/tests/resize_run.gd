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
	if DisplayServer.get_name()=="headless":
		await process_frame
		return
	await RenderingServer.frame_post_draw
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Resize_"+label+".png")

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

func enter_time(value):
	click("duration")
	await snap("")
	check(ui.dialog=="numeric","open duration")
	ui.name_box.text=str(value)
	ui.name_box.text_changed.emit(ui.name_box.text)
	click("apply")
	await snap("")
	check(ui.dialog=="" and ui.d.duration==value,"apply "+str(value))
	check(ui.run_length==ui.speed*value and ui.model.clock.target==value*1000000,"length & timer")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or not ProjectSettings.globalize_path("user://").contains("-test-"): quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	for fast in [false,true]:
		ui.open_data(ui.template(0,4,fast))
		await snap("panel")
		click("duration")
		await snap("entry")
		check(ui.name_box.text=="60","integer display")
		ui.apply_dialog()
		check(ui.dialog=="" and ui.undo.is_empty(),"unchanged")
		await snap("")
		click("duration")
		ui.name_box.text="70"
		ui.apply_dialog()
		check(ui.dialog=="numeric" and ui.invalid and ui.d.duration==60,"invalid")
		ui.close_dialog()
		await snap("")
		for length in [15,30,45,60]:
			await enter_time(length)
		var old=ui.d.items.duplicate(true)
		await enter_time(75)
		check(old.all(func(o):return o in ui.d.items),"preserve rocks")
		click("undo")
		await snap("")
		check(ui.d.duration==60,"undo")
		ui.open_data(ui.template(0,1,fast))
		await snap("")
		await enter_time(90)
		var w=ui.speed*60
		ui.d.strips=[[w-1000,0,0,0,0],[3000,20,-20,0,0],[ui.total-w-2000,0,0,0,0]]
		ui.rebuild()
		ui.act("tool3")
		for sec in [10,65,85]: ui.add_at(sec*ui.speed,0)
		ui.act("tool0")
		ui.section=17
		await snap("")
		await enter_time(60)
		check(ui.section==11 and ui.d.items.size()==1 and ui.model.obstacles.items.size()==1,"crop")
		check(ui.save(),"save")
		ui.open_data(ui.read(ui.Catalog.variant(ui.group,fast)),ui.group)
		await snap("")
		await enter_time(75)
		check(ui.d.items.size()==2 and ui.d.strips[1][0]==3000,"restore curve")
		await enter_time(90)
		check(ui.d.items.size()==3 and ui.d.strips.size()==3,"restore all")
		ui.d.strips=[[w-100,0,0,300,-120],[ui.total-w-200,0,0,0,0]]
		ui.rebuild()
		await enter_time(60)
		check(ui.d.strips[0][3]==100,"gap cut")
		await enter_time(90)
		check(ui.d.strips[0][3]==300 and ui.d.strips[0][4]==-120,"gap restore")
	print("RESIZE ERRORS ",errors)
	quit(errors)
