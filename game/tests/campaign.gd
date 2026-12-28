extends SceneTree
const Catalog=preload("res://editor/catalog.gd")
var errors=0
var ui
func _init(): run.call_deferred()
func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func shot(label):
	ui.queue_redraw()
	await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Campaign_"+label+".png")

func click(x,y):
	var e=InputEventMouseButton.new()
	e.position=Vector2(x,y)
	e.pressed=true
	e.button_index=MOUSE_BUTTON_LEFT
	ui._input(e)

func run():
	if not OS.get_environment("APPDATA").contains("campaign-test-") or not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	var panel=ui.campaign
	var reg=panel.store
	for mode in 3:
		for n in range(1,9 if mode==0 else 13):
			for fast in [false,true]:
				ui.open_data(ui.template(mode,n,fast))
				ui.d.review=4
				check(reg.valid(ui.d,reg.key(mode,n,fast)),"validate "+str([mode,n,fast]))
	var folder=Catalog.make(0,"궤도 탐사")
	ui.open_data(ui.template(0,1,false))
	ui.group=folder
	ui.act("run_free")
	ui.act("finish")
	ui.act("audit")
	check(ui.d.review==2 and ui.d.run_control=="FREE","FREE audit")
	ui.act("play")
	ui.model.x=ui.total-1
	ui.model.clock.elapsed=0
	ui.model.steer(1)
	ui.advance()
	ui.back()
	check(ui.d.review==3,"FREE clear")
	ui.act("approve")
	ui.act("approve")
	check(ui.d.review==4,"approve")
	for mode in 3:
		var dest=folder if mode==0 else Catalog.make(mode,["","잔해 지대","교차 사격"][mode])
		for fast in [false,true]:
			if mode==0 and not fast: continue
			ui.open_data(ui.template(mode,1 if mode==0 else 7,fast))
			ui.group=dest
			ui.d.review=4
			check(ui.save_copy("approved") and ui.save(),"fixture")
	ui.act("open")
	await shot("library")
	click(1150,91)
	check(panel.active,"open manager")
	check(reg.writable and reg.root.ends_with("data/campaign"),"project detection")
	reg.root="user://published"
	reg.writable=true
	panel.refresh()
	check(panel.visible.size()==6,"approvals")
	var draft=ui.d
	for i in 6:
		panel.action(ui,"publish:"+str(i))
		check(not panel.bad,panel.message)
	check(reg.ids().size()==6,"all registered")
	await shot("registered")
	for id in reg.ids():
		panel.play(ui,id)
		check(panel.player!=null,"launch "+id)
		if not panel.player: continue
		var p=panel.player
		check(p.d.fast_speed==id.ends_with("_F"),"speed")
		check(p.free_preview==(id=="RUN_001_N"),"control")
		p.freeze=0
		if p.d.mode==0: p.model.clock.elapsed=0
		p.advance()
		await shot(id)
		var esc=InputEventKey.new()
		esc.keycode=KEY_ESCAPE
		esc.pressed=true
		root.push_input(esc)
		check(panel.active,"escape keeps manager")
		check(panel.player==null and is_same(ui.d,draft),"return")
	panel.play(ui,"../RUN_001_N")
	check(panel.player==null and panel.bad,"invalid ID")
	var id="RUN_001_N"
	var prior=reg.lookup(id)
	var newer=prior.data.duplicate(true)
	newer.seed=75
	Catalog.store(Catalog.variant(folder,false),newer)
	check(reg.lookup(id).data.seed!=75,"draft isolation")
	Catalog.store(Catalog.variant(folder,false,true),newer)
	check(reg.lookup(id).data.seed!=75,"approval isolation")
	panel.box.text=id
	panel.find_rows()
	panel.action(ui,"publish:0")
	check(panel.pending and reg.lookup(id)==prior,"confirm required")
	panel.action(ui,"confirm")
	check(panel.bad and reg.lookup(id)==prior,"stale source must not replace")
	panel.action(ui,"publish:0")
	panel.action(ui,"confirm")
	check(reg.lookup(id).data.seed==75,"replace "+panel.message)
	check(Catalog.discard(folder) and reg.lookup(id).data.seed==75,"trash independence")
	print("CAMPAIGN TEST errors ",errors,"   ",ProjectSettings.globalize_path(reg.root))
	quit(errors)
