extends SceneTree
var errors=0
func _init(): run.call_deferred()
func check(ok,label):
	if not ok:
		errors+=1
		push_error(label)

func snap(ui,label):
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	if OS.get_environment("FLIGHT_SHOTS"):
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Planet_"+label+".png")

func mouse(ui,p,down):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=p
	e.pressed=down
	ui._input(e)

func run():
	var ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	ui.open_data(ui.template(0,1,false))
	ui.edited=false
	ui.act("new")
	ui.act("time60")
	await snap(ui,"start")
	mouse(ui,Vector2(725,195),true)
	var panel=ui.planet
	check(panel.active,"open")
	for k in 8:
		mouse(ui,Vector2(259+k*180,325+52*k),true)
		mouse(ui,Vector2((277 if k==4 else 367)+k*180,325+52*k),false)
	check(ui.d.planet.zones.size()==8,"drag")
	await snap(ui,"map")
	panel.command(ui,"num2")
	ui.name_box.text="115"
	ui.apply_dialog()
	panel.command(ui,"style")
	panel.command(ui,"gravity")
	ui.name_box.text="1.2"
	ui.apply_dialog()
	panel.command(ui,"remove")
	check(ui.d.planet.zones.size()==7,"delete")
	panel.command(ui,"undo")
	check(ui.d.planet.zones.size()==8,"undo")
	var path="user://planet_probe.json"
	check(ui.Catalog.store(path,ui.d),"store")
	ui.open_data(ui.Catalog.fetch(path))
	check(ui.d.planet.zones[7].v==115 and ui.d.planet.zones[7].style==1,"reload")
	ui.resize_run(75)
	ui.resize_run(60)
	ui.audit()
	check(ui.d.review==2,ui.note)
	for mode in ["run_auto","run_free"]:
		ui.act(mode)
		ui.launch(true)
		var m=ui.model
		check(m.bands.size()==1 and m.plates.size()==2 and m.patches.size()==1 and m.pools.size()==1 and m.vents.size()==1 and m.winds.size()==1 and m.ice_ranges.size()==1,"configure")
		if mode=="run_free": m.steer(1)
		for i in 350: ui.advance()
		check(m.gravity_slot==7 and m.x>600,"band entry")
		ui.playing.refresh()
		await snap(ui,mode)
		ui.back()
	for k in range(1,8):
		ui.section=floori(ui.d.planet.zones[k].a/5)
		ui.launch(false)
		var m=ui.model
		m.steer(1)
		var jumped=false
		for j in 360:
			if k==5 and not jumped and m.x>ui.d.planet.zones[k].a*ui.speed-290:
				m.press()
				jumped=true
			if ui.ended() or m.x>=ui.d.planet.zones[k].a*ui.speed+160: break
			ui.advance()
		ui.playing.refresh()
		await snap(ui,str(k))
		check(m.x>=ui.d.planet.zones[k].a*ui.speed,"part "+str(k))
		ui.back()
	ui.open_data(ui.template(0,1,true))
	ui.act("tool4")
	ui.d.weather.global_enabled=true
	panel.add_zone(ui,0,1,15)
	panel.add_zone(ui,2,1,15)
	panel.add_zone(ui,1,1,15)
	panel.add_zone(ui,1,2,5)
	check(ui.d.planet.zones.size()==3 and panel.hint!="","overlap")
	ui.act("run_auto")
	ui.launch(true)
	for j in 1000:
		if ui.ended(): break
		ui.advance()
	check(ui.model.skyfall.logbook.size()>0 and ui.model.now>1,"mixed weather")
	ui.back()
	ui.open_data(ui.template(0,1,false))
	panel.add_zone(ui,0,5,10)
	ui.launch(true)
	for j in 3900:
		if ui.ended(): break
		ui.advance()
	check(ui.model.clock.result.get("success",false),"finish")
	ui.back()
	print("PLANET errors=",errors)
	quit(errors)
