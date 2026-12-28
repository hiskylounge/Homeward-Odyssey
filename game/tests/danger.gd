extends SceneTree
var ui
var errors=0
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
	if OS.get_environment("FLIGHT_SHOTS"):
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Danger_"+label+".png")

func mouse(at,down):
	var e=InputEventMouseButton.new()
	e.position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	ui._input(e)

func drag(a,b):
	mouse(a,true)
	mouse(b,false)

func sim(rows,fast=false):
	var d=ui.template(0,1,fast)
	d.dangers=rows
	ui.open_data(d)
	var m=ui.grade_model()
	m.clock.elapsed=0
	m.steer(1)
	return m

func advance(m,n):
	for i in n: m.step()

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	var p=ui.danger_panel
	await shot("start")
	drag(Vector2(935,210),Vector2(935,210))
	check(p.active,"open toolbar")
	drag(Vector2(370,464),Vector2(490,466))
	p.action(ui,"box")
	drag(Vector2(900,335),Vector2(1030,394))
	p.action(ui,"chase")
	drag(Vector2(56,803),Vector2(300,840))
	check(p.rows.size()==3 and p.rows[2].b>ui.span,"cross section drag")
	await shot("panel")
	drag(Vector2(1720,440),Vector2(1720,440))
	check(ui.dialog=="numeric","numeric click")
	ui.name_box.text="485"
	ui.apply_dialog()
	check(p.rows[2].distance==485,"set distance")
	p.action(ui,"undo")
	check(p.rows[2].distance==780,"undo number")
	p.action(ui,"apply")
	check(ui.d.dangers.size()==3,"apply")
	var path="user://danger_test_%d.json"%OS.get_process_id()
	check(ui.Catalog.store(path,ui.d),"store")
	ui.open_data(ui.Catalog.fetch(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(ui.d.dangers[2].distance==780,"load")
	await shot("edit")
	ui.act("atlas")
	await shot("atlas")
	ui.atlas.active=false
	ui.act("play")
	ui.model.clock.elapsed=0
	advance(ui.model,55)
	ui.playing.refresh()
	await shot("play")
	check(ui.model.danger.chasing,"studio chase")
	ui.back()
	ui.section=1
	ui.launch(false)
	ui.model.step()
	check(ui.model.danger.chasing and ui.model.danger.front>2100,"partial start")
	ui.back()
	var ground={"kind":"ground","a":200,"b":420,"enabled":true}
	var box={"kind":"box","a":130,"b":400,"bottom":190,"top":270,"enabled":true}
	var first={"kind":"chase","a":200,"b":800,"slow":200,"fast":250,"distance":300,"enabled":true}
	var last={"kind":"chase","a":900,"b":1800,"slow":350,"fast":400,"distance":900,"enabled":true}
	check(p.Danger.issue([first,first])!="","overlap")
	check(p.Danger.issue([first,last])=="","distinct")
	for fast in [false,true]:
		var m=sim([ground],fast)
		advance(m,60)
		check(m.fail=="DANGER","ground")
		m=sim([ground],fast)
		m.press()
		advance(m,85)
		check(not m.fail,"jump over")
		m=sim([box],fast)
		advance(m,60)
		check(not m.fail,"under box")
		m=sim([box],fast)
		m.press()
		advance(m,40)
		check(m.fail=="DANGER","ceiling")
		m=sim([last,first],fast)
		advance(m,10)
		check(not m.danger.chasing,"pre entry")
		advance(m,12)
		check(m.danger.chasing and m.danger.rate==200,"first")
		m.steer(-1)
		advance(m,40)
		check(m.fail=="COLLAPSE","retreat")
		m=sim([last,first],fast)
		while m.x<830 and not m.fail: m.step()
		check(not m.danger.chasing,"end")
		m.steer(-1)
		advance(m,20)
		check(not m.danger.chasing,"no restart")
		m.steer(1)
		while m.x<930 and not m.fail: m.step()
		check(m.danger.chasing and m.danger.rate==400 and m.danger.front<40,"second")
		m.steer(0)
		advance(m,190)
		check(m.fail=="COLLAPSE","stand still")
		m=sim([last,first],fast)
		advance(m,200)
		check(not m.fail and not m.danger.chasing,"escape")
		var needle=ground.duplicate()
		needle.a=201
		needle.b=202
		m=sim([needle],fast)
		advance(m,32)
		check(m.fail=="DANGER","thin ground at speed")
		box.enabled=false
		m=sim([box],fast)
		m.press()
		advance(m,40)
		check(not m.fail,"disabled box")
		box.enabled=true
		var pad=ui.template(0,1,fast)
		pad.ledges=[{"x":0,"width":900,"y":300,"depth":60,"one_way":true}]
		pad.dangers=[ground]
		ui.open_data(pad)
		m=ui.grade_model()
		m.clock.elapsed=0
		m.y=300
		m.spawn_on_surface()
		m.steer(1)
		advance(m,36)
		check(m.support and not m.fail,"safe upper level")
		ui.d.dangers=[box]
		ui.rebuild()
		ui.list_objects()
		ui.preview.select(ui,0)
		check(ui.preview.paths[0].failed and ui.preview.paths[0].status.begins_with("위험"),"preview death")
		p.open(ui)
		p.action(ui,"remove")
		p.action(ui,"cancel")
		check(ui.d.dangers.size()==1,"cancel")
	ui.open_data(ui.template(0,1,false))
	ui.act("danger")
	await shot("tools")
	drag(Vector2(580,120),Vector2(580,120))
	drag(Vector2(450,317),Vector2(542,458))
	drag(Vector2(716,121),Vector2(716,121))
	drag(Vector2(810,330),Vector2(910,458))
	await shot("traps")
	check(p.rows.size()==2 and p.rows[0].kind=="drop" and p.rows[1].kind=="cycle","trap tools")
	drag(Vector2(1700,644),Vector2(1700,644))
	ui.name_box.text="0.4"
	ui.apply_dialog()
	p.action(ui,"once")
	check(p.rows[1].kind=="drop","switch to one shot")
	p.action(ui,"repeat")
	p.action(ui,"apply")
	check(ui.Catalog.store(path,ui.d),"save traps")
	ui.open_data(ui.Catalog.fetch(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(ui.d.dangers[1].delay==.4,"reload traps")
	ui.act("play")
	ui.model.clock.elapsed=0
	advance(ui.model,79)
	ui.playing.refresh()
	await shot("fall")
	advance(ui.model,40)
	check(ui.model.fail=="DROP_TRAP","auto hit")
	ui.back()
	for fast in [false,true]:
		var trap={"kind":"drop","a":800,"b":1000,"top":600,"bottom":0,"lead":600,"speed":800,"delay":.25,"enabled":true}
		var m=sim([trap],fast)
		while m.x<320: m.step()
		m.steer(0)
		advance(m,70)
		check(m.danger.traps[0].gone,"consumed")
		m.steer(1)
		advance(m,90)
		check(not m.fail and m.x>1000,"one shot clear")
		trap.kind="cycle"
		m=sim([trap],fast)
		while m.x<320: m.step()
		m.steer(0)
		advance(m,62)
		check(m.danger.traps[0].tip==0,"bottom pause")
		advance(m,30)
		check(m.danger.traps[0].tip>150,"return")
		advance(m,32)
		check(m.danger.traps[0].warning and not m.fail,"rearmed")
		m.x=900
		advance(m,65)
		check(m.fail=="DROP_TRAP","second descent")
		trap.enabled=false
		var overhead=trap.duplicate()
		overhead.enabled=true
		overhead.a=100
		overhead.b=500
		overhead.top=220
		overhead.bottom=0
		overhead.delay=2
		sim([overhead],fast)
		ui.list_objects()
		ui.preview.select(ui,0)
		check(ui.preview.paths[0].failed and ui.preview.paths[0].status.begins_with("낙하물"),"jump forecast")
		overhead.top=80
		overhead.bottom=0
		m=sim([overhead],fast)
		m.x=300
		m.y=300
		m.begin_flight(0)
		m.step()
		check(not m.fail,"chain safe")
		m=sim([trap],fast)
		advance(m,140)
		check(not m.fail,"disabled trap")
	print("DANGER errors ",errors)
	quit(errors)
