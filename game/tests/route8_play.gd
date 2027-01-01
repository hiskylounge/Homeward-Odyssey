extends SceneTree
## End-to-end route through real inputs and collision code. Test saves only.
const Main = preload("res://campaign/main.gd")
var page
var ship
var errors = 0
var acting = false
var snaps = []
var count = 0
var visual
var tapped = {}
var pausing = false
var finished = false
var device = OS.get_environment("HO_GEAR")
const STEPS = {"compass":["handle","beep"],"booster":["upper","burst","dive"],"stabilizer":["knock","tension","compare"]}

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	visual = DisplayServer.get_name() != "headless"
	run.call_deferred()

func key(kind,pressed):
	var e = InputEventKey.new()
	e.keycode = kind
	e.pressed = pressed
	root.push_input(e,true)

func tap(kind):
	key(kind,true)
	key(kind,false)

func check(ok,desc):
	if not ok:
		errors += 1
		printerr("FAIL ",desc)

func wait_frame():
	await process_frame
	await process_frame

func screen(tag):
	if tag in snaps: return
	snaps.append(tag)
	if visual and OS.get_environment("HO_CAPTURE"):
		await RenderingServer.frame_post_draw
		var image = root.get_texture().get_image()
		image.save_png(OS.get_environment("HO_CAPTURE").path_join(str(tag)+".png"))

func click(id):
	for area in ship.regions:
		if area[1] == id:
			var e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = area[0].get_center()
			e.pressed = true
			root.push_input(e,true)
			e = e.duplicate()
			e.pressed = false
			root.push_input(e,true)
			return
	check(false,"missing "+id)

func pilot():
	if not acting or not is_instance_valid(ship) or not ship.course or ship.layer: return
	var c = ship.course
	if c.result or not c.ready: return
	if c.mode == "RUN":
		for rock in c.rocks:
			if c.time >= rock[0]-0.43 and c.time < rock[0]-0.41 and not tapped.has(rock[0]):
				tapped[rock[0]] = true
				tap(KEY_SPACE)
	elif c.mode == "FLAPPY":
		if c.y > c.target + 33 and c.vy >= 0: tap(KEY_SPACE)
	elif c.phase == "fire":
		var need = c.y > 414
		if need != ship.held: key(KEY_SPACE,need)

func run():
	physics_frame.connect(pilot)
	# Keep actual keyboard, mouse, pause and changing physics ticks enabled.
	if visual and OS.get_environment("ROUTE8_HD") == "1":
		root.borderless = true
		root.size = Vector2i(1920,1080)
		await wait_frame()
	page = Main.new()
	root.add_child(page)
	await wait_frame()
	var button = null
	for child in page.stack.get_children():
		if child is Button and child.text.begins_with("8회 항해"): button = child
	check(button != null,"title")
	if not button:
		quit(1)
		return
	button.pressed.emit()
	ship = page.active
	print("Display ",root.size," / Korean voice ",not ship.voice.is_empty())
	ship.quiet = true
	await wait_frame()
	await screen("home")
	if not device: device = "translator"
	var prior = ship.store.generation
	if ship.store.bank>=0: click("@reset")
	else: tap(KEY_ENTER)
	await wait_frame()
	check(ship.layer=="gear" and ship.items.size()==4,"four devices")
	for j in ship.model.devices.keys().find(device):
		tap(KEY_DOWN)
		await wait_frame()
	await screen("gear")
	tap(KEY_ENTER)
	await wait_frame()
	await screen("equip_confirm")
	tap(KEY_ESCAPE)
	await wait_frame()
	check(ship.layer=="gear" and ship.store.generation==prior,"cancel preserves previous record")
	click("$equip/"+device)
	await wait_frame()
	tap(KEY_ENTER)
	await wait_frame()
	check(ship.model.s.gear==device and ship.store.generation==prior+1,"equipped "+device)
	await screen("route")
	check(ship.model.planet_hour(ship.pending_port())==(2 if device=="compass" else 0),"first bearing")
	check(ship.items==["read","hello"],"first input is a reply to the child")
	tap(KEY_DOWN)
	await wait_frame()
	check(ship.focus==1 and ship.pending_port()=="26","focus changes the answer, not the incident")
	await screen("answer2")
	tap(KEY_TAB)
	await wait_frame()
	check(ship.items==["look"] and ship.pending_port()=="30","optional call")
	await screen("other")
	check(ship.model.planet_hour(ship.pending_port())==(10 if device=="compass" else 0),"switched bearing")
	click("@other")
	await wait_frame()
	check(ship.focus==0 and ship.model.s.chosen.is_empty() and ship.model.s.rev==0 and ship.items==["read","hello"],"free switching")
	var start = Time.get_ticks_msec()
	var first_ref = false
	var second_ref = false
	var previous = ""
	while count < 4600 and Time.get_ticks_msec() - start < 125000:
		count += 1
		await process_frame
		var s = ship.model.s
		# Hidden test windows may lose OS focus during a course.
		if ship.layer == "pause":
			tap(KEY_ESCAPE)
			await wait_frame()
			continue
		if ship.layer == "error":
			check(false,"save error")
			break
		if not ship.items and not ship.course: continue
		var p = s.phase
		var label = p+" "+ship.layer+" "+str(s.rev)
		if label != previous:
			print("step ",label)
			previous = label
		if ship.layer == "confirm":
			if p == "rig": await screen("rig_confirm")
			tap(KEY_ENTER)
			continue
		if ship.layer == "sync":
			var expected_gap = (int(s.journal[[1,4,6][ship.sync_step]].id.right(2))+ship.sync_step)%3
			if ship.sync_step==0 and not ship.retry_sync:
				await screen("align")
				click("@align"+str((expected_gap+1)%3))
				await wait_frame()
				check(ship.retry_sync and ship.sync_step==0 and ship.model.s.rev==s.rev,"retry alignment")
			click("@align"+str(expected_gap))
			await wait_frame()
			continue
		if p == "finish":
			await screen("finish")
			finished = true
			break
		if p in ["retry","lost","blank","black"]:
			check(false,"loss "+p)
			break
		if ship.course:
			var c = ship.course
			if not c.ready:
				if not ship.items: continue
				acting = true
				tapped.clear()
				tap(KEY_ENTER)
				continue
			if p == "first" and c.time > 0.58 and not pausing:
				pausing = true
				tap(KEY_ESCAPE)
				var t = c.time
				await wait_frame()
				check(is_equal_approx(t,c.time),"paused")
				tap(KEY_ESCAPE)
			if c.time > (2.16 if c.mode=="RUN" else 1.01) and not snaps.has(p):
				await screen(p)
			continue
		acting = false
		if p == "result":
			await screen("result"+str(s.i))
			if s.i == 5 and not first_ref:
				first_ref = true
				click("@ref4")
				await wait_frame()
				check(ship.visit==4,"first ref")
				await screen("log")
				tap(KEY_RIGHT)
				await wait_frame()
				await screen("trait")
				tap(KEY_ESCAPE)
				await wait_frame()
			elif s.i == 8 and not second_ref:
				second_ref = true
				click("@ref7")
				await wait_frame()
				check(ship.visit==7,"second ref")
				tap(KEY_LEFT)
				await wait_frame()
				await screen("proof")
				tap(KEY_ESCAPE)
				await wait_frame()
		elif p == "route":
			await screen("nav"+str(s.i))
			if s.i==5: check("@other" not in ship.regions.map(func(r):return r[1]),"tow locked")
			if s.i==7: check(ship.items==["save","sand"],"rescue or escape in one scene")
		else: await screen("node_"+p)
		if p == "pay":
			var restored = ship.Storage.new()
			check(restored.restore() and restored.model.s.phase == "pay" and restored.model.s.rep==3,"pay checkpoint")
		if device=="compass":
			if p=="explore": check(ship.items==["handle","leave"],"ordinary exploration")
			if p=="rig": check(ship.items==["beep","cancel"],"ordinary tow")
			if p=="route" and s.i==8: check(ship.items==["16"],"ordinary approach")
		if p=="route" and s.i==8 and device=="booster":
			check(ship.items==[STEPS[device][2],"front"],"approach")
		if p == "result": click("next")
		elif p=="09" or (p=="route" and s.i==6): click("line")
		else: tap(KEY_ENTER)
	var summary = ship.model.summary()
	print("complete ",summary," frames ",count)
	var src = OS.get_environment("HO_CASES")
	if not src: src = "res://tests/route8_cases.json"
	var expected = JSON.parse_string(FileAccess.get_file_as_string(src)).scenarios[0]
	if device in STEPS:
		expected.expected.traits[4]=2.0
		expected.route.erase("story")
		expected.route[expected.route.find("bench")]=STEPS[device][0]
		expected.route[expected.route.find("voice")]=STEPS[device][1]
		if device!="compass":
			expected.route.insert(expected.route.find("16")+(4 if device=="stabilizer" else 1),STEPS[device][2])
		print("actions ",ship.model.s.trail)
	check(finished and first_ref and second_ref and pausing,"finish")
	check(JSON.parse_string(JSON.stringify(summary)) == expected.expected,"expected summary")
	check(ship.model.s.trail == expected.route,"expected actions")
	check(ship.model.s.sites.size() == 4,"protection")
	check(not FileAccess.file_exists("user://campaign/story.json"),"main save isolated")
	tap(KEY_ESCAPE)
	await wait_frame()
	click("@home")
	await wait_frame()
	tap(KEY_ESCAPE)
	await wait_frame()
	check(page.active==null and page.page.visible,"return")
	print("Route8 live errors ",errors)
	quit(1 if errors else 0)
