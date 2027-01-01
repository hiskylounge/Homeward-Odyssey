extends "res://campaign/route8/dashboard.gd"
signal closed
const Storage = preload("res://campaign/route8/storage.gd")
const Course = preload("res://campaign/route8/course.gd")
var save_root = "user://campaign/route8"
var before_layer = ""
var held = false
var voice = ""
var pending_save = ""
var retry_delay = 0.0
var feedback = {}
var speakers = []
var last_speech = ""
var journal_link = -1
var journal_targets = []
var quiet = false

func _ready():
	prepare_fonts()
	store = Storage.new(save_root)
	store.restore()
	model = store.model
	if DisplayServer.get_name() != "headless":
		var voices = DisplayServer.tts_get_voices_for_language("ko")
		if voices.size(): voice = voices[0]
		build_sounds()
	refresh()

func build_sounds():
	for i in 4:
		var speaker = AudioStreamPlayer.new()
		add_child(speaker)
		speakers.append(speaker)
	for pair in [["select",740,0.065],["jump",340,0.135],["pulse",210,0.085],["cue",965,0.28],["fail",132,0.25],["done",610,0.19]]:
		var wav = AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var bytes = PackedByteArray()
		var n = int(pair[2]*wav.mix_rate)
		bytes.resize(n*2)
		for i in n:
			var t = float(i)/n
			var bend = 1.0 + (0.45*t if pair[0]=="jump" else -0.27*t)
			var sample = sin(TAU*pair[1]*i/wav.mix_rate*bend)*sin(t*PI)*pow(1-t,1.4)
			bytes.encode_s16(i*2,int(5900*sample))
		wav.data = bytes
		feedback[pair[0]] = wav

func play(id):
	if quiet or speakers.is_empty(): return
	var speaker = speakers.pop_front()
	speaker.stream = feedback[id]
	speaker.play()
	speakers.append(speaker)

func say(line):
	last_speech = line
	if voice and not quiet: DisplayServer.tts_speak(line,voice,75,1.0,1.0,88,true)
	else: play("cue")

func _exit_tree():
	if voice and last_speech: DisplayServer.tts_stop()

func refresh():
	items.clear()
	regions.clear()
	held = false
	queue_redraw()

func switch(next,index=0):
	layer = next
	focus = index
	refresh()

func show_scene():
	course = null
	var s = model.s
	timer = 0.0
	retry_delay = 0.0
	advance_text = ""
	if model.moving():
		course = Course.new(s.phase,model.mode(),"hit" in s.flags)
	if s.phase == "consent":
		# The reply belongs to the speakers. It remains stable across a reload.
		consent = "no" if s.run.hash()%5 == 0 else "yes"
	switch("")

func submit(key):
	var s = model.s
	var old = s.phase
	var previous = course
	var was_held = held
	if not store.commit(key,s.rev):
		pending_save = key
		before_layer = layer
		switch("error")
		return
	var next = model.s.phase
	if next == "result": play("done")
	elif next == "retry" or key in ["miss","lose","slip","fall","fail"]: play("fail")
	else: play("select")
	if key == "yes" or key == "listen": say("다시 만났어. 반가워.")
	if key == "voice": say("뒤에서 알려 드릴게요.")
	show_scene()
	if previous and course and next in ["second","ring","fire"]:
		# Continue flight without another launch button. A cold load starts at the marker.
		course.y = previous.y
		course.vy = previous.vy
		start_course()
		held = was_held
	if old == "shot" and next == "fire":
		advance_text = "피격   ·   내구 1 남음" if key=="hit" else "첫 탄 회피   ·   반격"
		fade = 1.2
	elif next == "second":
		advance_text = "첫 표지 통과" if key=="hit" else "첫 표지 이탈"
		fade = 0.95
	elif next == "ring":
		advance_text = "줄이 늘어졌다   ·   복귀 기회 한 번"
		fade = 1.4

func start_course():
	course.start()
	if course.phase == "second" and "voice" in model.s.flags: say("이제 돌아요.")
	elif course.phase in ["second","ring"]: play("cue")
	elif course.phase == "shot" and "video" in model.s.flags: play("cue")
	refresh()

func ask(key,title,body):
	old_focus = focus
	before_layer = layer
	confirm_key = key
	confirm_text = title
	warning = body
	switch("confirm")

func back():
	match layer:
		"home": close()
		"confirm","log","pause":
			if layer == "pause" and voice and last_speech: DisplayServer.tts_resume()
			switch(before_layer,old_focus)
		"error":
			course = null
			store.restore()
			switch("home")
		"scan": switch("",1)
		"":
			if model.s.phase in ["black","blank"]: return
			before_layer = ""
			old_focus = focus
			if voice and last_speech: DisplayServer.tts_pause()
			switch("pause")

func close():
	set_process_input(false)
	closed.emit()

func open_log(n):
	if course or model.s.journal.is_empty() or model.s.phase in ["lost","blank","black"]: return
	if layer != "log":
		old_focus = focus
		before_layer = layer
	visit = n
	tab = 0
	journal_link = -1
	switch("log")

func choose(key):
	if key.begins_with("@ref"):
		open_log(int(key.substr(4)))
		return
	if key.begins_with("@tab"):
		tab = int(key.substr(4))
		journal_link = -1
		return
	match key:
		"@close": close()
		"@back","@menu": back()
		"@home","@reload":
			if voice and last_speech: DisplayServer.tts_stop()
			course = null
			store.restore()
			switch("home")
		"@folder": OS.shell_open(ProjectSettings.globalize_path(store.folder))
		"@reset": ask("$new","기존 8회 항해를 지울까요?","이 항해의 일지만 초기화됩니다. 본편과 개발용 저장은 그대로 남습니다.")
		"@resume": show_scene()
		"@log": open_log(model.s.journal.size())
		"@mute":
			quiet = not quiet
			if quiet and voice and last_speech: DisplayServer.tts_stop()
		"@ok": submit(confirm_key)
		"@save": submit(pending_save)
		"@launch": start_course()
		"@measure": submit("s37" if absf(sin(scan_t*2.2)) < 0.30 else "fail")
		_:
			var s = model.s
			if key == "$new":
				submit(key)
				return
			if s.phase == "route":
				var other = s.offered.duplicate()
				other.erase(key)
				var note = "약속한 수로로 출발합니다." if "tow" in s.flags else "유도기 지름길로 출발합니다."
				if other: note = "‘"+model.data.signals[other[0]].name+"’ 신호는 닫힙니다."
				ask(key,model.data.signals[key].location+" 방향으로 떠날까요?",note)
			elif key in ["voice","beep","steal"]:
				ask(key,"정거장 길을 포기할까요?","줄을 걸면 다음 항로는 수로로 정해집니다." if key!="steal" else "조향을 잃은 배에서 유도기를 떼고 지름길로 갑니다.")
			elif key == "pump":
				ask(key,"마지막 펌프를 요구할까요?","수송선에 남은 유일한 비상 펌프입니다.")
			elif s.phase == "force":
				ask(key,"이대로 귀환할까요?","힘을 받으면 지구가 위험해질 수 있습니다." if key=="accept" else "힘을 받지 않고 직접 방향을 잡습니다.")
			elif s.phase == "late" and key == "s37":
				scan_t = -0.71
				switch("scan")
			elif s.phase == "retry" and key == "end" and s.attempt<2:
				ask(key,"재도전을 포기할까요?","미완료 방문을 남기고 이 항해가 끝납니다.")
			else: submit(key)

func thrust():
	if course and course.ready and not course.result:
		course.press()
		play("jump" if course.mode=="RUN" else "pulse")

func point_at(pt):
	for i in range(regions.size()-1,-1,-1):
		if regions[i][0].has_point(pt): return regions[i][1]
	return ""

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and layer=="" and course and course.ready: back()

func _input(ev):
	if not is_node_ready() or is_queued_for_deletion(): return
	if ev is InputEventMouseMotion:
		var key = point_at(ev.position)
		if key in items: focus = items.find(key)
		return
	if not (ev is InputEventMouseButton or ev is InputEventKey): return
	get_viewport().set_input_as_handled()
	if ev is InputEventMouseButton:
		if ev.button_index != MOUSE_BUTTON_LEFT: return
		if not ev.pressed:
			held = false
			return
		var target = point_at(ev.position)
		if target:
			if target in items: focus = items.find(target)
			choose(target)
		elif not layer and course and course.ready:
			held = true
			thrust()
		return
	var code = ev.keycode
	if ev.echo: return
	if not ev.pressed:
		if code == KEY_SPACE: held = false
		return
	if code == KEY_ESCAPE:
		back()
		return
	if code == KEY_J:
		if layer == "log": back()
		elif layer == "": open_log(model.s.journal.size())
		return
	if layer == "log":
		if code == KEY_LEFT or code == KEY_RIGHT:
			tab = posmod(tab + (1 if code==KEY_RIGHT else -1),3)
			journal_link = -1
		elif code in [KEY_UP,KEY_DOWN]:
			var dir = 1 if code == KEY_DOWN else -1
			if tab == 0:
				visit = clampi(visit-dir,1,model.s.journal.size())
				journal_link = -1
			elif journal_targets: journal_link = posmod(journal_link+dir,journal_targets.size())
		elif code == KEY_TAB and journal_targets: journal_link = posmod(journal_link+1,journal_targets.size())
		elif code in [KEY_ENTER,KEY_KP_ENTER] and journal_targets: choose(journal_targets[maxi(0,journal_link)])
		return
	if layer == "" and course and course.ready:
		if code == KEY_SPACE:
			held = true
			thrust()
		return
	if not items: return
	if code in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_TAB]:
		focus = posmod(focus+(-1 if code in [KEY_UP,KEY_LEFT] else 1),items.size())
	elif code in [KEY_ENTER,KEY_KP_ENTER] or code == KEY_SPACE and ((course and layer=="") or layer=="scan"):
		choose(items[clampi(focus,0,items.size()-1)])

func _physics_process(dt):
	if layer or not course or not course.ready: return
	if course.result:
		retry_delay += dt
		if retry_delay >= (0.0 if course.phase in ["first","second","shot"] else 0.28):
			submit(course.result)
		return
	var hp = course.life
	var targets = course.turret
	course.tick(dt,held)
	if hp > course.life: play("fail")
	elif targets > course.turret: play("pulse")

func _process(dt):
	if layer != "pause":
		age += dt
		timer += dt
		fade = maxf(0.0,fade-dt)
		if layer == "scan": scan_t += dt
	queue_redraw()

func play_view():
	var c = course
	field(false,true)
	floor_shape(c)
	if c.mode == "RUN": ground(c)
	elif c.mode == "FLAPPY": flight(c,model)
	else: combat(c)
	top_bar(false)
	box(0,112,1920,56,Color("081529db"))
	text(93,121,STAGES[c.mode]+"    /    "+model.source().title,26,MINT,-1,true)
	text(775,122,model.source().body,24,ICE,1040,false,HORIZONTAL_ALIGNMENT_RIGHT)
	box(0,166,1920*minf(1.0,c.time/c.duration),5,MINT)
	var command = {"RUN":"Space    점프   /   공중에서 한 번 더","FLAPPY":"Space    짧게 누를 때마다 상승   /   놓으면 하강","SHOOTING":"Space    누르는 동안 상승과 발사   /   놓으면 하강"}[c.mode]
	bottom_bar(command+"        Esc    일시정지")
	if fade > 0 and advance_text:
		box(652,875,616,73,Color("0a1b31eb"))
		text(652,890,advance_text,28,GOLD,616,true,HORIZONTAL_ALIGNMENT_CENTER)
	if not c.ready:
		box(0,110,1920,885,Color("030c1972"))
		box(450,282,1020,514,Color("081829f7"),Color("456781"))
		text(511,333,STAGES[c.mode]+"    /    "+model.data.signals[model.s.port].location,25,MINT,-1,true)
		text(511,398,model.source().title,44,ICE,-1,true)
		var tip = c.tip
		if c.phase == "shot" and "video" in model.s.flags: tip = "선장의 영상과 일치한다. 첫 탄은 상단이다. 지나간 뒤 올라가며 발사하세요."
		elif c.phase == "first": tip = "아래 표지부터 통과하세요. 짧게 눌러 기체를 띄우고 놓아서 낮춥니다. 경계에 닿지 마세요."
		elif c.phase == "fire" and "hit" in model.s.flags: tip = "첫 탄에 맞았습니다. 내구 1로 포대에 반격합니다. "+tip
		para(511,484,tip,28,894,DIM)
		row(510,647,893,90,"@launch","비행 시작" if c.mode != "RUN" else "달리기 시작","Space 또는 클릭으로 조작","",27)

func _draw():
	regions.clear()
	items.clear()
	if layer == "home":
		home()
		return
	if layer == "log":
		log_view()
		journal_targets = []
		for pair in regions:
			if pair[0].position.x >= 700 and pair[0].position.y>220:
				if journal_link == journal_targets.size(): draw_rect(pair[0].grow(3),MINT,false,3)
				journal_targets.append(pair[1])
		return
	if layer == "scan":
		field()
		headline("송신탑    /    간격 측정","파형이 겹치는 순간","흰 점이 가운데 밝은 띠 안에 있을 때 한 번 누르세요.")
		box(109,547,1660,17,Color("415f74"))
		box(690,506,498,99,Color("298784a9"),MINT)
		glow(Vector2(939+830*sin(scan_t*2.2),556),19,ICE)
		row(110,743,779,106,"@measure","간격 측정","Space 또는 Enter")
		return
	if layer == "confirm" or layer == "error" or layer == "pause":
		if before_layer == "home" and layer=="confirm": home()
		elif course: play_view()
		else: normal()
		regions.clear()
		items.clear()
		box(0,0,1920,1080,Color("010815c4"))
		box(463,227,996,634,Color("091b30fc"),Color("668999"))
		if layer == "confirm":
			text(530,292,confirm_text,40,ICE,860,true)
			para(530,409,warning,30,853,DIM)
			row(529,564,864,94,"@ok","확정")
			row(529,678,864,94,"@back","돌아가기")
		elif layer == "error":
			text(530,307,"저장 중단",43,GOLD)
			para(530,409,store.note,30,858)
			row(529,564,864,94,"@save","저장 다시 시도")
			row(529,678,864,94,"@home","마지막 정상 저장으로 돌아가기")
		else:
			text(530,286,"항해 일시정지",40,ICE,-1,true)
			text(530,365,"나가면 마지막으로 저장된 구간부터 다시 시작합니다.",26,DIM)
			row(529,457,864,89,"@back","계속하기")
			row(529,564,864,89,"@mute","효과음과 구령   ·   "+("꺼짐" if quiet else "켜짐"))
			row(529,671,864,89,"@home","저장된 항해로 나가기")
		return
	if course: play_view()
	else: normal()
