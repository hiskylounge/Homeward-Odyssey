extends SceneTree
const Main=preload("res://campaign/main.gd")
var ui
var t
var errors=0
var checks=0
var visual=false

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	visual=DisplayServer.get_name()!="headless"
	run.call_deferred()

func check(ok,what):
	checks+=1
	if not ok:
		if errors<16: printerr("FAIL ",what)
		errors+=1

func snap(tag):
	await process_frame
	await process_frame
	if ui.stage:
		var last=ui.stack.get_child(-1)
		var bottom=ui.stack.position.y+last.get_rect().end.y
		check(bottom<968,tag+" content "+str(bottom))
		check(ui.first!=null and ui.first.get_global_rect().end.y<1080,tag+" button")
		if ui.stage.reading: check(ui.first.has_focus(),tag+" focus")
		check(ui.stack.get_children().all(func(c):return not c is Button or c.text not in ["타이틀","우주선 상태 및 항해 일지"]),tag+" tools")
	if visual:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+tag+".png")

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	root.push_input(e)
	e=e.duplicate()
	e.pressed=false
	root.push_input(e)

func press(b):
	var click=InputEventMouseButton.new()
	click.position=b.get_global_rect().get_center()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	root.push_input(click,true)
	click=click.duplicate()
	click.pressed=false
	root.push_input(click,true)

func run():
	ui=Main.new()
	root.add_child(ui)
	ui.trials()
	ui.direct_play=true
	ui.begin("A2-01",{"initial_system":"compass","compass":true})
	t=ui.trip
	await snap("first-contact")
	key(KEY_ENTER)
	await snap("greeting")
	check(ui.stage.cursor==1 and t.state.log.is_empty(),"reading no action")
	if errors: quit(1); return
	press(ui.first)
	await snap("voice")
	var initial=t.state.duplicate(true)
	var stored=FileAccess.get_file_as_string(t.path)
	key(KEY_SPACE)
	await snap("answer")
	key(KEY_ESCAPE)
	await snap("pause")
	check(ui.paused_view.size()>0,"menu opens")
	if not ui.paused_view: quit(1); return
	ui.stack.get_child(4).pressed.emit()
	await snap("systems")
	key(KEY_ESCAPE)
	check(ui.stage.cursor==1 and ui.first.has_focus(),"return same line")
	key(KEY_LEFT)
	check(ui.stage.cursor==0,"previous")
	for i in 4: ui.first.pressed.emit()
	await snap("offer")
	check(t.state==initial and stored==FileAccess.get_file_as_string(t.path),"reading does not commit")
	ui.first.pressed.emit()
	await snap("fuel")
	ui.first.pressed.emit()
	ui.first.pressed.emit()
	await snap("request")
	ui.first.pressed.emit()
	await snap("decision")
	check(ui.stage.answers.size()==3 and t.state.node=="A2-03","three replies")
	if errors: quit(1); return
	initial=t.state.duplicate(true)
	stored=FileAccess.get_file_as_string(t.path)
	for i in 3:
		press(ui.stage.answers[i])
		await snap("reaction"+str(i))
		check(ui.stage.pending==i and not ui.active,"pending response")
		key(KEY_BACKSPACE)
		await process_frame
		check(ui.stage.answers[i].has_focus(),"restore reply "+str(i))
	check(t.state==initial and stored==FileAccess.get_file_as_string(t.path),"uncommitted answers")
	press(ui.menu_button)
	check(not ui.paused_view.is_empty(),"click menu")
	ui.stack.get_child(5).pressed.emit()
	await snap("history")
	key(KEY_ESCAPE)
	check(ui.stage.deciding and ui.stage.answers[2].has_focus(),"restore selection from history")
	ui.stage.answers[1].pressed.emit()
	ui.first.pressed.emit()
	check(ui.active!=null and not t.state.has("fuel"),"launch after response")
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(ui.stage and ui.stage.pending==1 and t.state==initial,"abort preserves uncommitted response")
	ui.first.pressed.emit()
	key(KEY_ENTER)
	await process_frame
	await process_frame
	check(t.state.node=="A2-04" and t.state.fuel==4 and t.state.flags.together,"actual reply")
	await snap("escape")
	ui.first.pressed.emit()
	ui.first.pressed.emit()
	await snap("travel")
	if not t.state.node=="LEG2": quit(1); return
	t.state.run.offers=[{"event":"2막-S01","distance":1,"cost":1,"flight":""}]
	ui.show_scene()
	ui.first.pressed.emit()
	ui.finish_departure()
	await snap("lighthouse")
	ui.first.pressed.emit()
	check(ui.stage.pages[ui.stage.cursor][0]=="동료","companion responds")
	await snap("companion")
	check(ui.stage.deciding and ui.stage.in_cockpit,"act immediately on companion advice")
	key(KEY_BACKSPACE)
	check(ui.stage.cursor==0 and ui.stage.reading,"read contact again")
	ui.first.pressed.emit()
	await snap("event")
	ui.stage.answers[1].pressed.emit()
	await snap("result")
	check(ui.stage.receipt and t.state.run.completed==1,"result shown once")
	var result=t.state.duplicate(true)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	ui.first.pressed.emit()
	await snap("after-result")
	check(t.state==result and t.state.node=="LEG2" and not ui.stage,"continue without repeated settlement")
	for id in ["A3-05","A4-07","A5-01"]:
		t.state.node=id
		t.state.run.act=int(id.substr(1,1))
		t.state.message=""
		t.state.erase("planet")
		ui.show_scene()
		key(KEY_RIGHT)
		await snap(id)
	print("STORY STAGE checks ",checks," errors ",errors)
	quit(int(errors>0))
