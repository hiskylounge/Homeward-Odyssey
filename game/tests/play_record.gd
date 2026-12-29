extends SceneTree
const Main=preload("res://campaign/main.gd")
const Records=preload("res://campaign/play_record.gd")
const Store=preload("res://editor/catalog.gd")
var errors=0
var checks=0
var ui

func check(ok,what):
	checks+=1
	if not ok:
		printerr("FAIL ",what)
		errors+=1

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	run.call_deferred()

func read():
	return FileAccess.get_file_as_string(ui.record.path)

func press(code):
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=code
	root.push_input(key)

func meeting(gear):
	ui.trials()
	ui.begin("A2-01",{gear:true,"initial_system":gear})
	ui.apply_choice(0)
	ui.apply_choice(0)
	check(ui.trip.state.node=="A2-03","meeting")

func run():
	ui=Main.new()
	root.add_child(ui)
	check(Records.files().is_empty(),"no record on title")
	ui.begin("P01")
	var first=ui.record.path
	ui.choose(0)
	ui.choose(0)
	check(read().contains("맵 시작") and read().contains("RUN_050_N"),"log before result")
	press(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(read().contains("Esc 중단") and ui.trip.state.node=="P02","aborted")
	ui.choose(0)
	ui.active.model.clock.result={"success":false}
	ui.active.back()
	await process_frame
	await process_frame
	check(read().contains("재도전") and ui.trip.state.log.size()==1,"retry")
	var number=ui.record.number
	ui.title()
	check(ui.record.number==number,"viewing title does not count as resume")
	ui.first.pressed.emit()
	check(ui.record.path==first and ui.record.number==number+1 and read().contains("이어하기"),"resume same file")
	ui.choose(0)
	press(KEY_ENTER)
	await process_frame
	await process_frame
	check(ui.trip.state.node=="P03" and read().contains("Enter 즉시 클리어"),"Enter completion")
	var original=read()
	ui.begin("P01")
	check(first!=ui.record.path and FileAccess.get_file_as_string(first)==original,"restart preserves old file")
	var story=FileAccess.get_file_as_string(ui.trip.path)

	# Losing the first required flight ends the run before any fuel is supplied.
	meeting("compass")
	ui.launch_registered(0,ui.trip.options()[0])
	ui.active.model.outcome="bottom"
	ui.active.back()
	await process_frame
	await process_frame
	var death=ui.record.path
	var content=read()
	check(death.ends_with("_preview.txt") and ui.trip.state.node=="END-bad","early death")
	for term in ["A2-03","연료 3","연료 4","연료 5","FLAPPY_TRIAL","직접 플레이","bottom","END-bad","종료 사유  탈출에 실패"]:
		check(content.contains(term),"failed flight "+term)
	ui.apply_choice(0)
	check(ui.trip.state.node=="SUMMARY" and read().contains("END-bad → SUMMARY"),"summary preserved")
	var complete=read()
	var log_size=ui.trip.state.log.size()
	ui.play_records(ui.show_scene,death.get_file())
	await process_frame
	await process_frame
	var reader=ui.stack.get_child(3)
	check(reader is RichTextLabel and reader.get_parsed_text().begins_with("[#%04d]"%ui.record.number),"latest event first")
	check(reader.get_parsed_text().contains("종료 사유") and ui.stack.get_child(-1).get_rect().end.y+ui.stack.position.y<=1080,"readable report")
	ui.stack.get_child(-1).pressed.emit()
	check(read()==complete and ui.trip.state.log.size()==log_size,"view is read only")

	# Unidentified route costs are visible only in the retrospective report.
	meeting("translator")
	ui.apply_choice(0)
	ui.apply_choice(0)
	ui.trip.state.run.offers[0].cost=3
	ui.trip.state.fuel=1
	ui.choose(0)
	check(ui.trip.state.node=="END-bad" and read().contains("연료  1 → 0"),"fuel loss")
	for term in ["필요 연료 3","연료 ?","항해 도중 연료","성공 모의 처리","여행 완료 0"]:
		check(read().contains(term),term)
	check(FileAccess.get_file_as_string(death)==complete,"new test does not replace old ending")

	meeting("compass")
	ui.apply_choice(1)
	ui.apply_choice(0)
	var offers=ui.trip.state.run.offers
	offers[0].flight="SHOOTING"
	offers[0].cost=2
	offers[1].cost=3
	ui.choose(0)
	ui.apply_choice(0,false)
	check(read().contains("기체를 잃었다") and read().contains("실패 모의 처리"),"cross loss")
	check(read().contains("연료  4 → 2") and read().contains("항로 2"),"cost and choices")

	meeting("compass")
	ui.apply_choice(0)
	ui.apply_choice(0)
	ui.trip.state.run.offers[0].flight=""
	ui.choose(0)
	var visits=ui.trip.state.run.visits
	ui.launch_registered(Main.EXPLORE,Main.PLANET_RUN)
	press(KEY_KP_ENTER)
	await process_frame
	await process_frame
	check(ui.trip.state.run.visits==visits+1 and read().contains("100%") and read().contains("Enter 즉시 클리어"),"planet clear")
	check(FileAccess.get_file_as_string("user://campaign/story.json")==story,"preview isolated")

	# Pre-recording saves and invalid metadata must load without opening arbitrary paths.
	var old=Store.fetch("user://campaign/story.json")
	old.erase("play_id")
	check(Store.store("user://campaign/story.json",old),"legacy fixture")
	ui.title()
	ui.first.pressed.emit()
	check(read().contains("이 시점부터 상세 기록"),"resume legacy")
	ui.choose(0)
	var resumed=ui.record.path
	ui.title()
	ui.first.pressed.emit()
	check(ui.record.path==resumed and ui.trip.state.node=="P02","persist migrated id")
	old.play_id="../bad-path"
	Records.identify(old)
	check(old.play_id.is_valid_int() and old.play_id.length()==20,"safe id")
	check(Records.files().size()==7,"archive count")
	ui.play_records(ui.title,"missing_story.txt")
	check(ui.stack.get_child(2).text.contains("찾을 수 없습니다"),"never show a different run for a missing file")
	ui.first.pressed.emit()
	check(ui.stack.get_child(3) is RichTextLabel,"all runs remain available")
	ui.play_records(ui.title,death.get_file())
	check(ui.stack.get_child(2).text.contains(death.get_file()),"specific recorded run")
	check(ui.stack.get_child(3).get_parsed_text().contains("탈출에 실패"),"inspect prior loss after new run")
	print("PLAY RECORD checks ",checks," errors ",errors)
	quit(int(errors>0))
