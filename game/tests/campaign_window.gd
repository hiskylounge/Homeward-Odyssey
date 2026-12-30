extends SceneTree
# Real campaign controls and map callbacks in an isolated window. The full
# content sweep runs headless too. No writes to user saves outside the fixture.
const Main=preload("res://campaign/main.gd")
var errors=0
var checks=0
var visual=false
var ui
var t

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	visual=DisplayServer.get_name()!="headless"
	run.call_deferred()

func check(ok,msg):
	checks+=1
	if not ok:
		if errors<20: printerr("FAIL ",msg)
		errors+=1

func tap(code):
	var k=InputEventKey.new()
	k.keycode=code
	k.pressed=true
	root.push_input(k)
	k=k.duplicate()
	k.pressed=false
	root.push_input(k)

func click(button):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=button.get_global_rect().get_center()
	e.pressed=true
	root.push_input(e,true)
	e=e.duplicate()
	e.pressed=false
	root.push_input(e,true)

func inspect(tag,save=false):
	await process_frame
	await process_frame
	check(ui.first!=null,"enabled "+tag)
	if ui.stage and ui.stage.in_cockpit:
		var cab=ui.stage.art
		var label=cab.text_body
		check(label.get_rect().end.y<cab.buttons[0].position.y,"text "+tag+" "+str(label.get_rect()))
		for b in cab.buttons:
			var w=ui.font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
			check(w+b.detail.get_combined_minimum_size().x+46<=b.size.x,"width "+tag)
			check(not cab.survey or not b.get_rect().intersects(cab.survey.get_rect()),"survey "+tag)
			check(not b.get_rect().intersects(cab.hint.get_rect()),"controls "+tag)
	else:
		check(ui.stack.get_global_rect().end.y<=(965 if ui.stage else 1080),"layout "+tag+" "+str(ui.stack.get_global_rect()))
		if ui.stage and ui.stage.reading:
			for child in ui.page.get_children():
				if child is Label and child.position.y>=970:
					check(not child.get_rect().intersects(ui.stage.advance.get_rect()),"hint "+tag)
					check(child.get_rect().end.y<=1080,"hint bottom "+tag)
	if save and visual:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+tag+".png")

func flight():
	ui.trials()
	ui.direct_play=true
	ui.begin("A2-01",{"compass":true})
	t=ui.trip
	for id in ["A2-01","A2-02","A2-03","A2-04"]: check(t.resolve(id,0),"prepare "+id)
	t.state.run.offers=[{"event":"2막-S21","cost":1,"distance":1,"flight":"SHOOTING"}]
	check(t.commit(t.state),"fixture")
	ui.show_scene()
	await process_frame
	click(ui.first)
	ui.arrive_on_course()
	if not ui.active: ui.choose(0)
	check(ui.active and t.state.fuel==2,"paid")
	tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(not ui.active and t.state.node=="CROSS","abort")
	ui.title()
	ui.trials()
	ui.first.pressed.emit()
	t=ui.trip
	await inspect("resume",true)
	check(t.state.node=="CROSS" and t.state.fuel==2 and t.state.log.size()==5,"restore paid")
	tap(KEY_ENTER)
	if not ui.active: check(false,"resume flight"); return
	# Advance past the countdown, feed real Space input, then use the debug
	# shortcut to isolate the arrival and optional exploration transitions.
	while ui.active.freeze>0: ui.active._physics_process(1.0/60)
	tap(KEY_SPACE)
	check(ui.active.pending==1 and ui.active.d.mode==2,"shoot input")
	await physics_frame
	await physics_frame
	check(ui.active.tick>0 and ui.active.pending==0,"shoot tick")
	tap(KEY_ENTER)
	await process_frame
	await process_frame
	check(t.state.node=="2막-S21" and t.state.fuel==2 and t.can_explore(),"arrival")
	await inspect("distress",true)
	tap(KEY_RIGHT)
	await inspect("offer",true)
	click(ui.stage.explorer)
	check(ui.active and ui.active.d.mode==0,"surface")
	while ui.active.freeze>0 or ui.active.model.clock.elapsed<0: ui.active._physics_process(1.0/60)
	tap(KEY_SPACE)
	await physics_frame
	await physics_frame
	check(ui.active.model.air,"jump")
	tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(t.can_explore() and t.state.run.visits==0 and t.state.fuel==2,"abort surface")
	click(ui.stage.explorer)
	tap(KEY_ENTER)
	await process_frame
	await process_frame
	var filled=t.state.fuel
	check(not t.can_explore() and t.state.run.visits==1 and filled>2,"exploration")
	click(ui.first)
	await inspect("after-landing")
	click(ui.stage.answers[0])
	await inspect("gift",true)
	check(t.state.fuel==filled-1 and t.state.run.completed==1 and t.state.log[-1].has("reply"),"gift")
	var snapshot=t.state.duplicate(true)
	click(ui.stage.art.journal)
	await inspect("journal",true)
	click(ui.stack.get_child(-1))
	tap(KEY_ENTER)
	await process_frame
	check(snapshot==t.state and t.restore() and t.state.run.completed==1 and t.state.fuel==filled-1,"receipt only once")
	await inspect("signals",true)
	# A mandatory action with no remaining landing is shown as a single
	# button. Its fuel warning must match the earlier multi-action display.
	var risk_state=t.state.duplicate(true)
	t.state.node="3막-S44"
	t.state.run.destination="3막-S44"
	ui.show_scene()
	check(ui.stage.art.hint.text.contains("2칸") and ui.stage.art.hint.text.contains("Space"),"single risk")
	t.state=risk_state
	# A real loss in the timed RUN, distinct from Esc and debug completion.
	t.state.run.offers=[{"event":"2막-S03","cost":1,"distance":1,"flight":""}]
	ui.show_scene()
	ui.first.pressed.emit()
	ui.finish_departure()
	ui.choose(0)
	var p=ui.active
	for tick in 1100:
		if not p.playing: break
		p._physics_process(1.0/60)
	await process_frame
	await process_frame
	check(not ui.active and not t.state.log[-1].success and t.state.run.completed==2,"unassisted failure")
	check(t.state.run.phase=="" and ui.stage.receipt,"no post on loss")
	await inspect("missed",true)

func scenes():
	ui.trials()
	ui.chapter_start("A4-01","A")
	t=ui.trip
	var base=t.state.duplicate(true)
	for chapter in ["prologue","act1","act2","act3","act4","act5"]:
		for id in t.source.read("main/"+chapter):
			if not (id.begins_with("A") or id.begins_with("P") or id.begins_with("END-")) or id in ["A2-TEST-END","A2-DRIFT"]: continue
			var s=base.duplicate(true)
			if chapter in ["prologue","act1"]:
				s.erase("run")
				s.erase("fuel")
				s.flags={}
			elif id.begins_with("END-"):
				s.run.ending=id.trim_prefix("END-")
				s.flags.together=false
				if s.run.ending=="bad": s.run.loss="항해 도중 연료가 떨어졌다."
			else:
				s.run.act=int(id[1])
				if id=="A2-04": s.run.reply=0
				if id.begins_with("A4-") and id not in ["A4-01","A4-02","A4-03","A4-04"]: s.flags.together=false
			t.state=s
			s.node=id
			ui.show_scene()
			for i in ui.stage.pages.size():
				if i: ui.stage.forward()
				if id=="A4-10": ui.stage.art.age=3.4
				await inspect(id+str(i),id in ["A3-PHOTO","A4-10","A4-02","A4-09","END-true","END-normal","P04"])
			if ui.stage.options.size()>1:
				ui.stage.decide()
				await inspect(id+"-choices",id=="A4-02")
			if id=="A2-03":
				for j in 3:
					ui.stage.pick(j)
					await inspect(id+"-choice"+str(j),j==2)
					ui.stage.previous()
	for id in t.voyage.events:
		var event=t.voyage.events[id]
		if visual and id not in ["4막-S71","4막-S73","4막-S72","3막-S43","3막-S53","2막-S13"]: continue
		for phase in (["","post"] if event.has("post") else [""]):
			var s=base.duplicate(true)
			s.node=id
			s.run.act=int(id.left(1))
			s.flags.translator=true
			s.flags.stabilizer=true
			s.run.snapshot=4
			s.run.phase=phase
			s.run.marks={"research":true,"R_MID":true}
			s.run.destination="" if id=="4막-S71" else id
			s.planet=2
			if id=="4막-S73": s.run.path="B"
			if id in ["4막-S63","4막-S72","4막-S73","4막-S76","4막-S80","4막-S84"]: s.flags.together=false
			t.state=s
			ui.show_scene()
			await inspect(id+phase,visual)
			while ui.stage.cursor+1<ui.stage.pages.size(): ui.stage.forward()
			if not ui.stage.deciding: ui.stage.decide()
			await inspect(id+phase+"-options",visual)
			for b in ui.stage.answers:
				check(not b.text.contains("RUN") and not b.text.contains("FLAPPY") and not b.text.contains("SHOOTING"),"mode "+id)

func run():
	ui=Main.new()
	root.add_child(ui)
	await flight()
	await scenes()
	print("CAMPAIGN WINDOW checks ",checks," errors ",errors)
	quit(int(errors>0))
