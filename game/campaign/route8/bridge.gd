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
const SOURCES = [2,5,7]
var sync_step = 0
var retry_sync = false
var journal_link = -1
var journal_targets = []
var quiet = false

func _ready():
	prepare_fonts()
	practice = practice or OS.get_cmdline_user_args().has("--rewards")
	if practice:
		save_root = save_root.path_join("route8_rewards/%d-%d" % [int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	store = Storage.new(save_root)
	store.restore()
	model = store.model
	if DisplayServer.get_name() != "headless":
		var voices = DisplayServer.tts_get_voices_for_language("ko")
		if voices.size(): voice = voices[0]
		build_sounds()
	if practice:
		submit("$rescue")
	else: refresh()

func build_sounds():
	for i in 4:
		var speaker = AudioStreamPlayer.new()
		add_child(speaker)
		speakers.append(speaker)
	for pair in [["select",740,0.065],["jump",340,0.135],["tug",166,0.36],["pulse",210,0.085],["cue",965,0.28],["fail",132,0.25],["done",610,0.19]]:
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
	signal_index = 0
	course = null
	var s = model.s
	timer = 0.0
	retry_delay = 0.0
	advance_text = ""
	if model.moving():
		course = Course.new(s.phase,model.mode(),"hit" in s.flags)
		course.configure(s)
	if s.phase == "consent":
		# The reply belongs to the speakers. It remains stable across a reload.
		consent = "no" if s.run.hash()%5 == 0 else "yes"
	switch("")

func submit(key):
	var s = model.s
	var old = s.phase
	var previous = course
	var was_held = held
	var port = ""
	if old=="route" and not key.begins_with("$") and key not in s.offered: port = pending_port()
	if not store.commit(key,s.rev,port):
		pending_save = key
		before_layer = layer
		switch("error")
		return
	var next = model.s.phase
	# The gate is already open. Let the two ripples meet without a second confirmation.
	if next == "water" and key == "gate":
		submit("meet")
		return
	if next == "footing": play("fail")
	elif next == "result": play("done")
	elif next == "retry" or key in ["miss","lose","slip","fall","fail"]: play("fail")
	else: play("select")
	if key == "yes" or key == "listen": say("다시 만났어. 반가워.")
	if next=="handoff":
		if "tension" in model.s.flags: play("tug")
		elif "voice" not in model.s.flags: answer_beacon(model.s.rev)
	if key == "voice": say("위로 꺾을 때 제가 부를게요.")
	show_scene()
	if previous and course and next in ["second","ring","fire"]:
		# Continue flight without another launch button. A cold load starts at the marker.
		course.y = previous.y
		course.vy = previous.vy
		course.hurt = previous.hurt
		start_course()
		held = was_held
	if previous and previous.spent and previous.hurt>0 and next in ["second","ring","fire"]:
		advance_text = "첫 충격 완충   ·   직접 조종하세요"
		fade = 1.0
	elif old == "shot" and next == "fire":
		advance_text = "피격   ·   내구 1 남음" if key=="hit" else "첫 탄 회피   ·   반격"
		fade = 1.2
	elif next == "second":
		advance_text = "첫 표지 통과" if key=="hit" else "첫 표지 이탈"
		fade = 0.95
	elif next == "ring":
		advance_text = "줄이 늘어졌다   ·   복귀 기회 한 번"
		fade = 1.4

func answer_beacon(rev):
	for sound in ["select","select","cue"]:
		if layer or model.s.rev!=rev or model.s.phase!="handoff": return
		play(sound)
		await get_tree().create_timer(0.22).timeout

func start_course():
	course.start()
	if course.phase == "second" and "voice" in model.s.flags: say("지금, 위로!")
	elif course.phase=="second" and course.tension: play("tug")
	elif course.phase=="second" and course.burst: play("jump")
	elif course.phase=="ring": play("cue")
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
		"gear": switch("home",1 if store.bank>=0 else 0)
		"confirm","log","pause":
			if layer == "pause" and voice and last_speech: DisplayServer.tts_resume()
			switch(before_layer,old_focus)
		"error":
			course = null
			store.restore()
			switch("home")
		"scan": switch("",1)
		"sync": switch("",0)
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

# Three offsets are previews, not new story choices. Commit s61 exactly once.
func alignment():
	var rec = model.s.journal[SOURCES[sync_step]-1]
	return (int(rec.id.right(2))+sync_step)%3

func align_signal(index):
	if layer!="sync": return
	if index!=alignment():
		retry_sync = true
		play("fail")
		return
	play("cue")
	if sync_step==2:
		submit("s61")
	else:
		sync_step += 1
		retry_sync = false
		switch("sync")

func sync_view():
	var rec = model.s.journal[SOURCES[sync_step]-1]
	field()
	bottom_bar("↑ ↓   간격 고르기        Enter   맞추기        Esc   분석으로 돌아가기")
	text(100,74,"귀환   /   여덟 파형 대조        %02d   /   03"%(sync_step+1),27,MINT,-1,true)
	text(95,151,"침묵이 겹치는 곳",54,ICE,-1,true)
	para(100,258,"다른 다섯 줄의 빈칸은 이미 한 줄로 맞았다. 남은 세 기록의 빈칸도 금색 세로선에 맞춰 보자.",29,836,DIM)
	text(100,393,NUM[rec.visit-1]+"  "+rec.title,27,MINT,-1,true)
	para(100,448,Scenes.recall(model.s,rec),26,819,ICE)
	var correct = alignment()
	var aligned = focus==correct
	var x0=991
	box(x0,181,835,620,BOX,STEEL)
	text(x0+42,221,"수신 시각     /     항해 일지",24,DIM)
	var note = "맞으면 Enter 또는 해당 간격을 클릭하세요."
	if retry_sync and not aligned: note = "빈칸이 어긋났다. 다른 간격을 맞춰 보세요."
	if aligned: note = "빈칸이 일치한다. 선택해서 고정하세요."
	text(x0+41,728,note,24,MINT if aligned else GOLD)
	var center = x0+439
	line(center,284,center,694,GOLD,2)
	for i in 8:
		var active = i+1==rec.visit
		var later = SOURCES.find(i+1)>sync_step
		var y = 305+51*i
		var gap = center+(focus-correct)*96 if active else center
		if later: gap += (SOURCES.find(i+1)*2-3)*114
		var col = GOLD if active else (STEEL if later else MINT)
		text(x0+33,y-16,NUM[i],22,col)
		var points = PackedVector2Array()
		for x in range(x0+84,x0+782,3):
			var pulse_h = 0 if abs(x-gap)<=33 else (10+6*sin(x*0.18+i))*sin(x*0.56+i)
			points.append(Vector2(x,y+pulse_h))
		draw_polyline(points,col,2,true)
		if active: box(gap-32,y-16,64,32,Color(GOLD,0.2),GOLD)
	for j in 3:
		row(100,608+108*j,836,90,"@align"+str(j),["0.2초 앞당겨 맞춘다","원래 시각으로 맞춘다","0.2초 늦춰 맞춘다"][j],"","0"+str(j+1),29)

func choose(key):
	if key.begins_with("$equip/"):
		var device = key.trim_prefix("$equip/")
		var warning_text = "여덟 번의 항해 동안 장치를 바꿀 수 없습니다."
		if store.bank>=0: warning_text += " 확정하면 이전 8회 항해와 일지를 새 기록으로 교체합니다. 본편 저장은 유지됩니다."
		ask(key,model.devices[device]+" 연결",warning_text)
		return
	if key=="@other":
		if layer=="" and model.s.phase=="route" and model.s.offered.size()==2:
			signal_index=1-signal_index
			timer=0
			play("select")
			switch("")
		return
	if key.begins_with("@align"):
		align_signal(int(key.right(1)))
		return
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
		"@reset","$new":
			switch("gear",maxi(0,model.devices.keys().find(preferred)))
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
			if key=="$rescue":
				submit(key)
				return
			if key in ["voice","beep","steal","high","burst","tension"]:
				ask(key,"정거장 길을 포기할까요?","줄을 걸면 다음 항로는 수로로 정해집니다." if key!="steal" else "조향을 잃은 배에서 유도기를 떼고 지름길로 갑니다.")
			elif key == "pump":
				ask(key,"마지막 펌프를 요구할까요?","수송선에 남은 유일한 비상 펌프입니다.")
			elif s.phase == "force":
				ask(key,"이대로 귀환할까요?","힘을 받으면 지구가 위험해질 수 있습니다." if key=="accept" else "힘을 받지 않고 직접 방향을 잡습니다.")
			elif s.phase == "late" and key == "s61":
				sync_step = 0
				retry_sync = false
				switch("sync")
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
	if code==KEY_TAB and layer=="" and model.s.phase=="route" and model.s.offered.size()==2:
		choose("@other")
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
			var missed = model.can_recover() and course.result == model.FOOTHOLDS[course.phase]
			submit("stumble" if missed else course.result)
		return
	var hp = course.life
	var targets = course.turret
	var was_shielded = course.shield
	var until = course.duration-course.time
	course.tick(dt,held)
	if course.warn_early and course.phase=="first" and until>0.78 and until-dt<=0.78: play("cue")
	if was_shielded and course.spent:
		if not store.commit("absorb",model.s.rev):
			pending_save = "absorb"
			before_layer = ""
			switch("error")
			return
		advance_text = "첫 충격 완충   ·   다음 충격에 주의"
		fade = 1.25
		play("pulse")
	elif hp > course.life: play("fail")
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
	if c.mode == "RUN":
		ground(c)
		if c.ready and not c.result and c.phase in model.FOOTHOLDS:
			var gap = c.jump_in()
			if gap>0 and c.jumps==0:
				var now = gap <= 0.55
				var tint = MINT if now else GOLD
				box(237,865,362,82,BOX,tint)
				text(237,879,"지금 점프  ·  Space" if now else "점프까지  %.1f초" % maxf(0,gap-0.55),29,tint,362,true,HORIZONTAL_ALIGNMENT_CENTER)
				box(237,939,362*(1.0-clampf((gap-0.55)/2.0,0,1)),7,tint)
				if now:
					line(355,821,488,821,MINT,7)
					glow(Vector2(418,820),8,MINT)
	elif c.mode == "FLAPPY": flight(c,model)
	else:
		combat(c)
		if c.phase=="shot" and "video" in model.s.flags:
			var eta = maxf(0.0,c.arrival_time()-c.time)
			draw_dashed_line(Vector2(100,515),Vector2(1460,515),MINT,4,14)
			text(132,547,"선장 영상    /    이 선 아래에서 대기",25,MINT)
			text(113,210,"첫 탄 도달    %.1f초" % eta if eta>0 else "지금 상승",32,GOLD,670,true)
		if c.phase=="fire" and "video" in model.s.flags:
			var wait = maxf(0,c.next_shot-c.time)
			var aim = 478.0 + 89.0*sin(c.next_shot*1.14)
			draw_dashed_line(Vector2(480,aim),Vector2(1446,aim),GOLD,2,16)
			text(315,206,"선장 영상    /    다음 발사까지 %.1f초" % wait,26,GOLD)
	top_bar(false)
	box(0,112,1920,56,Color("081529db"))
	text(93,121,STAGES[c.mode]+"    /    "+model.source().title,26,MINT,-1,true)
	var brief = model.source().body
	if c.high: brief = "첫 번째 좁은 표지까지 미리 올라간다." if c.phase=="first" else "같은 높이로 두 번째 표지를 지난다."
	if "outer" in model.s.flags: brief = "외곽 진입   /   포격 간격 3.1초"
	if c.device=="booster" and Gear.cushion_id(c.phase):
		brief = ("완충 1회 남음" if c.shield else "완충 없음")+"     /     "+brief
		if c.shield: ring(c.X,c.y,111,Color(MINT,0.55),3)
	text(775,122,brief,24,ICE,1040,false,HORIZONTAL_ALIGNMENT_RIGHT)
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
		if c.phase=="second" and "voice" in model.s.flags: tip = "후미에서 위로 꺾으라는 구령이 들리면 상승하세요."
		elif c.phase=="copy": tip = "전송 고리에 기체를 맞추세요. 통과하면 상대의 접속이 끊깁니다."
		elif c.phase=="cart": tip = "먼지 사이의 원을 통과해 수레길을 확인하세요."
		elif c.phase=="unlock": tip = "누르면 상승하며 발사합니다. 두 번 맞히고 붉은 조준선은 피하세요."
		if c.phase == "shot" and "video" in model.s.flags:
			tip = "선장 영상과 일치합니다. 첫 탄이 지나갈 때까지 아래에 머무세요. 그 뒤 누르면 상승하며 발사합니다."
		elif c.phase=="first" and not (c.high or c.tension or c.burst): tip = "아래 표지부터 통과하세요. 짧게 눌러 기체를 띄우고 놓아서 낮춥니다. 경계에 닿지 마세요."
		elif c.phase == "fire" and "hit" in model.s.flags: tip = "첫 탄에 맞았습니다. 내구 1로 포대에 반격합니다. "+tip
		if c.phase=="shot":
			if "dive" in model.s.flags: tip = "사선 아래로 진입합니다. 완충은 없습니다. 첫 탄이 지나간 뒤 상승하며 직접 반격하세요."
			elif "outer" in model.s.flags: tip = "외곽에서는 첫 탄이 늦게 도착합니다. 아래에서 기다린 다음 3.1초마다 날아오는 포격 사이에 반격하세요."
			elif c.shield: tip = "첫 피격은 완충기가 막습니다. 사선 아래에서 첫 탄을 보낸 뒤 직접 반격하세요."
		para(511,484,tip,28,894,DIM)
		row(510,661,893,90,"@launch",{"RUN":"달리기 시작","FLAPPY":"비행 시작","SHOOTING":"교전 시작"}[c.mode],"Space 또는 클릭으로 조작","",27)
		if c.phase=="shot" and "video" in model.s.flags:
			line(508,622,790,622,RED,3)
			glow(Vector2(771,622),4,GOLD)
			text(817,596,"%.1f초 뒤 첫 탄 통과   →   상승하며 반격"%c.arrival_time(),23,GOLD)
		if "waive" in model.s.flags and c.phase in ["shot","mine","cart"]:
			var advice = {"mine":"발판이 셋입니다. 마지막까지 뛰세요.","cart":"먼지 아래로 원이 보이면 높이를 맞추세요.","shot":"조준선에서 멀어진 뒤 반격하세요."}
			text(510,603,"수송선 선장    “"+advice[c.phase]+"”",23,GOLD)
		if c.phase=="first" and c.shield:
			text(510,593,"완충 준비   /   충격은 한 번 막지만 놓친 표지는 복구하지 않습니다.",23,GOLD)
		if c.phase=="first" and "voice" in model.s.flags:
			text(510,593,"후미   “먼저 아래로요. 위로 꺾을 땐 제가 부를게요.”",25,GOLD)

func _draw():
	regions.clear()
	items.clear()
	if layer=="gear":
		equipment()
		return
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
	if layer == "sync":
		sync_view()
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
		if before_layer=="gear" and layer=="confirm": equipment()
		elif before_layer == "home" and layer=="confirm": home()
		elif course: play_view()
		elif before_layer=="sync": sync_view()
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
			if practice: row(529,773,864,68,"$rescue","⑦ 구조 직후로 돌아가기")
		return
	if course: play_view()
	else: normal()
