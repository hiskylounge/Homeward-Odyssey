extends SceneTree
const Main=preload("res://campaign/main.gd")
var ui
var t
var errors=0
var count=0

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	run.call_deferred()

func check(ok,msg):
	count+=1
	if not ok:
		printerr("FAIL ",msg)
		errors+=1

func fixture(compass,fuel,cost):
	t.start("A2-01",{"initial_system":"compass" if compass else "translator","compass":compass,"translator":not compass})
	var s=t.state
	s.node="LEG2"
	s.fuel=fuel
	s.run.leg=s.node
	s.run.offers=[{"event":"2막-S08","cost":cost,"distance":cost,"flight":"FLAPPY"}]
	return s

func run():
	ui=Main.new()
	root.add_child(ui)
	ui.trials()
	ui.begin("A2-01",{"translator":true})
	t=ui.trip
	var s=fixture(false,2,3)
	var hidden=t.options()
	s.run.offers[0].cost=1
	check(t.options()==hidden and not hidden[0].blocked,"hidden")
	s.run.offers[0].cost=3
	check(t.commit(s) and t.restore() and t.state.run.offers.size()==1 and t.state.run.offers[0].event=="2막-S08" and t.state.run.offers[0].cost==3 and t.state.run.offers[0].flight=="FLAPPY","before")
	check(t.resolve("LEG2",0) and t.state.node=="END-bad" and t.state.run.completed==0,"drift")
	s=fixture(true,2,3)
	check(not t.resolve("LEG2",0) and t.state.fuel==2,"blocked")
	s.fuel=3
	check(t.resolve("LEG2",0) and t.restore() and t.state.node=="CROSS" and t.state.fuel==0,"paid once")
	check(t.resolve("CROSS",0) and t.restore() and t.can_explore(),"zero")
	t.state.planet=2
	check(t.commit(t.state) and t.restore() and t.explore(false,67,100) and t.restore(),"partial")
	check(t.state.fuel==2 and not t.explore(true,100,100) and t.state.run.visits==1,"no repeat")
	s=fixture(true,4,2)
	s.planet=2
	check(t.explore(true,1,1) and t.restore() and t.state.fuel==5 and t.state.message.contains("초과 2"),"overflow")
	s=fixture(true,0,2)
	s.planet=0
	check(t.explore(false,0,1) and t.restore() and t.state.node=="END-bad","spent")
	s=fixture(false,3,1)
	s.flags.booster=true
	var costs=t.voyage.policy.fuel_trial.costs
	for d in [1,2,3]:
		t.voyage.policy.fuel_trial.costs=[d]
		s.run.offers=[]
		t.arc.prepare(s)
		check(s.run.offers[0].cost==maxi(1,d-1) and t.options()==hidden,"boost")
	t.voyage.policy.fuel_trial.costs=costs
	s.run.act=3
	s.run.leg="LEG31"
	s.flags.stabilizer=true
	var pool=t.arc.candidates(s)
	check("3막-S35" not in pool and "3막-S40" not in pool and "3막-S37" in pool,"filter")
	s=fixture(true,3,2)
	s.run.offers.append({"event":"2막-S05","cost":3,"distance":3,"flight":""})
	s.planet=2
	s.run.step=1
	s.run.completed=1
	s.run.jumps=1
	s.message="구조 신호를 확인하고 피난선에 통신 좌표를 전송했다.  ·  여행 완료 1회"
	var prior=s.duplicate(true)
	ui.show_scene()
	await process_frame
	await process_frame
	check(ui.stack.position.y+ui.stack.get_child(-1).get_rect().end.y<1080 and ui.first.text.contains("잔량 1"),"layout")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://bridge.png")
	var button=ui.menu_button
	var old_focus=ui.first
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=button.get_global_rect().get_center()
	click.pressed=true
	root.push_input(click,true)
	click=click.duplicate()
	click.pressed=false
	root.push_input(click,true)
	check(ui.stack.get_child(1).text=="잠시 멈춤","mouse")
	ui.stack.get_child(4).pressed.emit()
	check(ui.stack.get_child(1).text=="이번 항해","status")
	ui.stack.get_child(-1).pressed.emit()
	ui.first.pressed.emit()
	check(t.state==prior and old_focus.has_focus(),"status focus")
	for i in 3: s.run.offers.append(s.run.offers[0].duplicate())
	ui.show_scene()
	await process_frame
	await process_frame
	check(ui.stack.position.y+ui.stack.get_child(-1).get_rect().end.y<1080,"many"+str(ui.stack.size))
	ui.stack.get_child(7).pressed.emit()
	check(ui.first.text.contains("항로 3"),"page")
	var key=InputEventKey.new()
	key.keycode=KEY_ENTER
	key.pressed=true
	root.push_input(key)
	key=key.duplicate()
	key.pressed=false
	root.push_input(key)
	await process_frame
	check(t.state.node=="CROSS" and t.state.fuel==1,"keyboard")
	for id in ["2막-S05","2막-S13","3막-S58"]:
		s=fixture(false,4,1)
		s.node=id
		s.run.destination=id
		s.run.phase="" if id=="2막-S13" else "post"
		check(t.options().any(func(o):return o.get("hint")=="번역기 대응"),id+" translated")
		s.flags.translator=false
		check(t.options().all(func(o):return not o.choice.begins_with("ML")),id+" unknown")
	s=fixture(true,3,1)
	s.node="A4-CHASE"
	s.run.act=4
	t.arc.resolve(s,0,true)
	check(s.run.locked.has("compass") and not s.flags.compass,"removed")
	s.node="A4-06R"
	t.arc.resolve(s,0,true)
	check(s.flags.compass and s.run.locked.is_empty(),"recovered")
	print("BRIDGE checks ",count," errors ",errors)
	quit(int(errors>0))
