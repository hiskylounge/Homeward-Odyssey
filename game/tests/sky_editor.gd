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
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Sky_"+label+".png")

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

func drag_to(p):
	var e=InputEventMouseMotion.new()
	e.position=p
	ui._input(e)
	tap(p,false)

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or DisplayServer.get_name()=="headless": quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	for fast in [false,true]:
		ui.open_data(ui.template(0,1,fast))
		await snap("")
		click("tool4")
		await snap("global")
		check(not ui.d.weather.global_enabled,"fresh stage")
		click("sky1")
		await snap("")
		var rect=ui.mini_rect()
		var p=rect.position+Vector2(rect.size.x*1.5/12,70)
		tap(p)
		drag_to(p+Vector2(rect.size.x/12,0))
		await snap("")
		click("sky_apply")
		await snap("zone")
		check(ui.d.weather.zones.keys().size()==2 and ui.d.weather.zones.has("1"),"range")
		click("sky2")
		await snap("")
		place(12*ui.speed,0)
		await snap("")
		tap(pos(12*ui.speed,0))
		drag_to(pos(13*ui.speed,0))
		await snap("point")
		check(ui.d.weather.pins==[13*ui.speed] or absf(ui.d.weather.pins[0]-13*ui.speed)<1,"move")
		click("sky_delete")
		check(ui.d.weather.pins.is_empty(),"delete")
		click("undo")
		check(ui.save(),"save")
		ui.open_data(ui.read(ui.Catalog.variant(ui.group,fast)),ui.group)
		check(ui.d.weather.pins.size()==1 and ui.d.weather.zones.size()==2,"reload")
		var sim=ui.make_model()
		var plan=[]
		var index=0
		var random_count=0
		var fixed_count=0
		for tick in 1500:
			if sim.clock.result: break
			if plan and plan.front()<=sim.tick:
				sim.press()
				plan.pop_front()
			sim.step()
			while index<sim.skyfall.logbook.size():
				var row=sim.skyfall.logbook[index]
				index+=1
				if row.event!="spawn": continue
				plan.clear()
				for offset in row.route: plan.append(sim.tick+offset)
				var b=row.body
				if b.get("fixed",false):
					fixed_count+=1
					check(b.x==ui.d.weather.pins[0] and b.vx==0 and b.surface!="","fixed ground")
				else:
					random_count+=1
					check(sim.x>=ui.span and sim.x<3*ui.span,"region only")
					var x=b.x+b.vx*(b.stop-b.at)
					check(x>=ui.span and x<3*ui.span,"landing")
		print(fast," RANDOM ",random_count," FIXED ",fixed_count," ",sim.now," ",sim.fail)
		check(random_count>0 and fixed_count==1,"both")
		ui.act("tool4")
		ui.act("sky1")
		ui.pick_zone(1)
		ui.act("sky_clear")
		check(not ui.d.weather.zones.has("1"),"clear")
		ui.act("sky0")
		ui.act("sky_toggle")
		check(ui.d.weather.global_enabled,"global")
		ui.d.weather.global_enabled=false
		ui.d.weather.zones={}
		var hit=ui.make_model()
		for i in 1080:
			hit.step()
			if hit.clock.result: break
		check(hit.fail=="METEOR" and hit.skyfall.victim.get("fixed",false),"pin collision")
		ui.resize_run(90)
		ui.d.weather.pins=[80*ui.speed]
		ui.resize_run(60)
		check(ui.d.weather.pins.size()==1 and ui.d.weather.pins[0]>ui.total,"hidden")
		ui.resize_run(90)
		check(ui.d.weather.pins[0]<ui.total,"restored")
	print("SKY ERRORS ",errors)
	quit(errors)
