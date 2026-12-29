extends SceneTree
const Main=preload("res://campaign/main.gd")
var ui
var t
var errors=0
var count=0

func check(ok,msg):
	count+=1
	if not ok:
		errors+=1
		printerr("FAIL ",msg)

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	run.call_deferred()

func shot(tag,seconds=1.8):
	var art=ui.page.get_child(0)
	art.age=seconds
	art.queue_redraw()
	var before=t.state.duplicate(true)
	await process_frame
	await process_frame
	check(before==t.state,"visual side effect "+tag)
	if art is Main.Cockpit:
		check(art.text_body.get_rect().end.y<=art.buttons[0].position.y,"cockpit text "+tag+" "+str(art.text_body.get_rect()))
		for b in art.buttons:
			check(b.get_rect().end.y<=art.hint.position.y,"command bottom "+tag)
			var width=ui.font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
			check(width+b.detail.get_combined_minimum_size().x+46<=b.size.x,"command width "+tag+" "+b.text)
	var bottom=ui.stack.position.y+ui.stack.get_child(-1).get_rect().end.y
	check(bottom<(968 if ui.stage else 1080),"layout "+tag+" "+str(bottom))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+tag+".png")

func run():
	ui=Main.new()
	root.add_child(ui)
	t=ui.trip
	await shot("title")
	ui.trials()
	ui.begin("P03-OPEN")
	t=ui.trip
	ui.first.pressed.emit()
	ui.stage.answers[1].grab_focus()
	await shot("device")
	check(ui.page.get_child(0).device==1,"focus compass")
	ui.trials()
	ui.stack.get_child(-2).pressed.emit()
	await process_frame
	await process_frame
	check(ui.direct_play and ui.stack.position.y+ui.stack.get_child(-1).get_rect().end.y<=1080,"direct menu")
	ui.toggle_direct()
	ui.begin("A2-01",{"initial_system":"compass","compass":true})
	t=ui.trip
	ui.apply_choice(0)
	await shot("meeting")
	ui.apply_choice(0)
	ui.apply_choice(0)
	for n in 5:
		if t.state.node=="LEG2": break
		ui.apply_choice(0)
	var s=t.state
	s.run.offers=[{"event":"2막-S01","distance":1,"cost":1,"flight":""},{"event":"2막-S10","distance":2,"cost":2,"flight":"FLAPPY"}]
	ui.show_scene()
	await shot("bridge")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=ui.page.get_child(0).buttons[1].get_global_rect().get_center()
	click.pressed=true
	root.push_input(click,true)
	click=click.duplicate()
	click.pressed=false
	root.push_input(click,true)
	await process_frame
	check(t.state.node=="CROSS" and t.state.fuel==1,"click second route")
	if errors: quit(1); return
	if is_instance_valid(ui.departure):
		ui.departure.set_process(false)
		ui.departure.age=0.63
		ui.departure.queue_redraw()
		await shot("launch")
		ui.finish_departure()
	await shot("cross",0.35)
	ui.apply_choice(0)
	t.state.planet=2
	ui.show_scene("",0,false,"arrive")
	await shot("arrival",0.4)
	while ui.stage.reading: ui.first.pressed.emit()
	await shot("crystals")
	check(t.state.run.completed==0 and t.can_explore(),"arrival only")
	click=click.duplicate()
	click.position=ui.stage.explorer.get_global_rect().get_center()
	click.pressed=true
	root.push_input(click,true)
	click=click.duplicate()
	click.pressed=false
	root.push_input(click,true)
	check(ui.stack.get_child(1).text=="일반 행성 탐험","surface marker")
	await shot("landing")
	ui.first.pressed.emit()
	await process_frame
	check(ui.active and ui.active.tick==0 and ui.active.freeze>0,"frozen on descent")
	if DisplayServer.get_name()!="headless":
		await create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://descent.png")
		await create_timer(1.45).timeout
		check(ui.active and ui.active.tick>0,"running after landing")
	if ui.active: ui.active.back()
	await process_frame
	await process_frame
	check(t.can_explore() and t.state.fuel==1,"abort keeps opportunity")
	ui.direct_play=true
	ui.choose(-1)
	check(ui.active and ui.active.map_id=="RUN_TRIAL","direct preview")
	if ui.active: ui.active.back()
	await process_frame
	await process_frame
	ui.direct_play=false
	ui.finish_planet(true,15,15)
	await shot("return",0.83)
	check(t.state.fuel==4 and not t.can_explore(),"refuel once")
	t.state=s
	ui.show_scene()
	ui.apply_choice(0)
	ui.finish_departure()
	await shot("relay")
	ui.apply_choice(0)
	check(ui.stage.receipt,"result before orbit")
	ui.first.pressed.emit()
	await shot("orbit")
	t.state=s
	s.flags.compass=false
	s.run.offers.resize(1)
	s.fuel=1
	ui.show_scene()
	var old=ui.page.get_child(0)
	var visible=[old.buttons[0].text,old.buttons[0].detail.text,old.buttons[0].get_rect(),old.text_body.text,old.buttons[0].disabled]
	check(old.buttons.size()==1 and not t.options()[0].has("cost") and not t.options()[0].has("report"),"one unpriced route")
	s.run.offers[0].cost=3
	s.run.offers[0].event="2막-S06"
	ui.show_scene()
	var art=ui.page.get_child(0)
	check(visible==[art.buttons[0].text,art.buttons[0].detail.text,art.buttons[0].get_rect(),art.text_body.text,art.buttons[0].disabled],"hidden cost and event do not affect cockpit")
	ui.apply_choice(0)
	ui.finish_departure()
	await shot("loss")
	for end in ["normal","true","machine","exp","dark","rock"]:
		t.state.node="END-"+end
		t.state.run.ending=end
		ui.show_scene()
		await shot("end-"+end)
	if DisplayServer.get_name()=="headless":
		for id in t.voyage.events:
			t.state=s
			s.run.ending=""
			s.node=id
			s.run.destination=id
			s.run.act=int(id.left(1))
			s.run.leg={2:"LEG2",3:"LEG31",4:"LEG41"}[s.run.act]
			s.planet=2
			s.message="자동 도착  ·  목적지 사건을 결정하세요."
			ui.show_scene()
			await shot(id)
			for step in ui.stage.pages.size():
				if ui.stage.reading: ui.first.pressed.emit()
			check(ui.stage.deciding and ui.stage.answers.size()>0,"choice "+id)
			await shot(id+" decisions")
	print("VISTA checks ",count," errors ",errors)
	quit(int(errors>0))
