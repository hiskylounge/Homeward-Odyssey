extends RefCounted
# Local reading position and uncommitted answers live here, never in Journey.state.
const Lines=preload("res://campaign/story_lines.gd")
const Cockpit=preload("res://campaign/cockpit.gd")
const Chapter=preload("res://campaign/chapter_view.gd")
const Vista=preload("res://campaign/vista.gd")
const MODES=Cockpit.COMMANDS
var ui
var state
var scene
var pages
var options
var explorer
var note
var retry
var cursor=0
var deciding=false
var pending=-1
var start=0
var art
var motion
var receipt=false
var advance
var more
var answers=[]
var reading=false
var info=""
var facts=""
var remembered=-1
var survey_here=false
var in_cockpit=false

func _init(host,source,data,notice,again,animation,is_result=false):
	ui=host
	state=source
	scene=data
	note=notice
	retry=again
	motion=animation
	receipt=is_result
	options=ui.trip.options()
	survey_here=ui.trip.can_explore() and source.get("run",{}).get("destination","")!=""
	in_cockpit=state.has("run") and (state.run.destination!="" or state.node in ["A2-04","COMMS","E01","E02","E03","CONTACT"] or (is_result and motion=="return")) and not state.run.ending
	pages=Lines.pages(state,scene)
	if receipt:
		var settled=ui.trip.state
		var entry=settled.log.back()
		var heading="탐험 결과" if motion=="return" else "선택의 결과"
		var report=settled.message.trim_prefix("탐험 결과   ·   ")
		if motion=="return":
			heading="지표를 끝까지 달렸다" if entry.success else "중간에 돌아왔다"
		elif not entry.success:
			heading="협상 결렬" if settled.run.phase=="fallback" else "목표를 놓쳤다"
		elif entry.key.ends_with(" / 관찰"):
			heading="항해 일지"
		var line=report if report else entry.result
		if in_cockpit and motion!="return":
			var split=line.find("  ·  ")
			if split>=0:
				facts=line.substr(split+5).strip_edges()
				line=line.left(split)
		if motion=="return": line=entry.thought+"\n"+line
		if entry.get("reply",""): line+="\n동료    "+entry.reply
		elif entry.key.ends_with(" / 관찰"): line+="\n"+entry.get("thought","")
		pages=[[heading,line]]
	elif state.message and not ui.acknowledged and not state.node.begins_with("END-"):
		info=state.message.trim_suffix("  ·  목적지 사건을 결정하세요.").trim_suffix("  /  사건을 마치면 여행 완료")
		if state.node=="A2-04" and state.has("fuel"):
			info=("동행" if state.flags.together else "단독")+"    ·    연료 %d    ·    기계 행성 좌표 수신"%state.fuel
	if retry: cursor=pages.size()-1

func chapter():
	var id=state.node
	if id.begins_with("P0"): return "프롤로그"
	if id.begins_with("END-"): return "에필로그"
	if id.begins_with("A1-"): return "1막   고독한 우주"
	if id=="COMMS" or id in ["E01","E02","E03"]: return "선내 교신"
	var run=state.get("run",{})
	return "%d막"%int(run.get("act",2))

func render():
	var old_art=art
	if not in_cockpit and is_instance_valid(old_art): old_art.get_parent().remove_child(old_art)
	var line=pages[cursor]
	if not in_cockpit and deciding and Lines.COMPANION.has(state.node): line=pages[0]
	if pending>=0: line=Lines.RESPONSES[pending]
	var title=scene.title
	var nameplate=line[0] if line[0] else title
	if in_cockpit: ui.screen("","","")
	else: ui.screen("",nameplate,line[1])
	ui.stage=self
	answers=[]
	explorer=null
	advance=null
	more=null
	if in_cockpit and not receipt and cursor==pages.size()-1 and (options.size()>1 or survey_here):
		deciding=true
	reading=not deciding or pending>=0
	if in_cockpit:
		art=Cockpit.new()
		art.conversation(self,line)
		return
	if old_art:
		art=old_art
	elif state.node.begins_with("A1-"):
		art=Chapter.new(scene.view)
		art.scale=Vector2(5.6,5.6)
		art.position=Vector2(-384,47)
	else:
		art=Vista.new("story",state,motion)
	ui.page.add_child(art)
	ui.page.move_child(art,0)
	ui.page.clip_contents=true
	if art is Vista:
		art.cinematic=true
		art.decision=not reading
		art.beat=cursor
		art.answer=pending
		art.speaking=line[0] in ["기계","낯선 기계","동료"]
		art.position.y=-145 if reading and art.kind in ["sand","city","surface"] and state.node not in ["A4-05J","A4-06J","A4-07"] else 0
		if not reading and art.action=="arrive": art.age=maxf(art.age,1.6)
		art.queue_redraw()
	var box=ui.stack
	box.get_child(0).hide()
	box.get_child(1).add_theme_font_size_override("font_size",30)
	box.get_child(1).add_theme_color_override("font_color",Color("ffce90") if line[0]=="나" else Color("8df4e2"))
	box.get_child(2).add_theme_font_size_override("font_size",36)
	box.get_child(2).add_theme_color_override("font_color",Color("f4f5fc"))
	box.get_child(2).custom_minimum_size.y=0
	box.add_theme_constant_override("separation",11)
	if reading:
		var body=box.get_child(2)
		body.text=Cockpit.wrap_words(ui.font,body.text,1610,36)
		dialogue()
	else:
		choices()
	var head=chapter()
	if title!=nameplate and title!=head: head+="     /     "+title
	tag(head,Vector2(88,42),1450,25,"c6d2e6")
	ui.menu_key()
	ui.page.queue_redraw()

func tag(text,pos,width,px,tint):
	var l=Label.new()
	l.text=text
	l.position=pos
	l.size.x=width
	l.add_theme_font_override("font",ui.font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(tint))
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	ui.page.add_child(l)
	return l

func dialogue():
	var box=ui.stack
	box.position=Vector2(142,746)
	box.size=Vector2(1620,0)
	var backdrop=ColorRect.new()
	backdrop.color=Color("091122f5")
	backdrop.position=Vector2(0,704)
	backdrop.size=Vector2(1920,376)
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.page.add_child(backdrop)
	ui.page.move_child(backdrop,1)
	var trim=ColorRect.new()
	trim.color=Color("65cbbf")
	trim.position=Vector2(142,704)
	trim.size=Vector2(74,4)
	backdrop.add_sibling(trim)
	var caption=""
	var go
	var hint=""
	if receipt:
		caption="항로 확인" if ui.trip.arc.cfg.legs.has(ui.trip.state.node) else "계속"
		go=ui.after_receipt
	elif pending>=0:
		caption="탈출한다"
		go=ui.choose.bind(pending)
		hint=options[pending].hint+"    ·    "+controls(options[pending])
	elif cursor+1<pages.size():
		caption="다음"
		go=forward
	elif options.size()>1 or survey_here:
		caption="대답하기" if state.node=="A2-03" else "장치 선택" if state.node=="P03-OPEN" else "행동 선택"
		go=decide
	elif options.size()==1:
		caption="다시 도전한다" if retry else options[0].label
		go=ui.choose.bind(0)
		hint=controls(options[0])
	else:
		caption="메뉴"
		go=ui.pause_game
	if info and cursor==0 and pending<0:
		tag(info,Vector2(92,108),1450,25,"ffda9f")
	if note: tag(note,Vector2(92,605),1700,26,"ffe1ac")
	ui.option(caption+"    ›",go)
	advance=ui.first
	advance.reparent(ui.page,false)
	advance.custom_minimum_size=Vector2(205,68)
	advance.add_theme_font_size_override("font_size",27)
	advance.alignment=HORIZONTAL_ALIGNMENT_CENTER
	for key in ["normal","hover","pressed","focus"]:
		var style=advance.get_theme_stylebox(key)
		style.content_margin_left=22
		style.content_margin_right=22
	advance.reset_size()
	advance.position=Vector2(1780-advance.size.x,970)
	advance.grab_focus()
	box.set_deferred("size",Vector2(1620,0))
	if pending>=0 or cursor>0:
		previous_button(Vector2(136,970),"‹    답변 변경" if pending>=0 else "‹    이전")
	if hint:
		var tip=tag(hint,Vector2(370,970),advance.position.x-392,22,"ffcf93" if Lines.risk(scene) else "aabfda")
		tip.custom_minimum_size.y=68
		tip.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	elif pages.size()>1 and pending<0:
		var indicator=""
		for i in pages.size(): indicator+=("●   " if cursor==i else "○   ")
		tag(indicator,Vector2(845,990),235,20,"8bc8cb")
	# Large click area only for reading. Never start a map or commit a reply
	# with an arbitrary click on the illustration.
	if pending<0 and not receipt and (cursor+1<pages.size() or options.size()>1 or survey_here):
		var zone=Button.new()
		zone.flat=true
		zone.focus_mode=Control.FOCUS_NONE
		zone.position=Vector2(0,114)
		zone.size=Vector2(1920,842)
		for k in ["hover","pressed","normal"]: zone.add_theme_stylebox_override(k,StyleBoxEmpty.new())
		zone.pressed.connect(ui.invoke.bind(ui.page.get_instance_id(),go))
		ui.page.add_child(zone)

func controls(option):
	if not option.mode: return ""
	var text=MODES[option.mode]
	if state.node in ["P02","P03-RUN"]: text="← → 또는 A D  이동     ·     "+text
	if Lines.risk(scene): text+="    ·    실패 시 항해 종료"
	elif state.node=="A3-05": text+="    ·    실패하면 대화 없이 항구로 복귀"
	elif state.node.begins_with("P0") or state.node.begins_with("A1-"): text+="    ·    재도전 가능"
	return text

func choices():
	var box=ui.stack
	box.position=Vector2(102,166)
	box.size=Vector2(965,0)
	box.add_theme_constant_override("separation",12)
	box.get_child(2).add_theme_font_size_override("font_size",31)
	box.get_child(2).custom_minimum_size.y=88
	var limit=mini(start+4,options.size())
	for i in range(start,limit):
		var o=options[i]
		var text=o.label
		if state.node!="A2-03" and o.get("hint",""): text+="     ·     "+o.hint
		if o.mode and state.node!="A2-03": text+="     ·     "+Cockpit.ACTION[o.mode]
		ui.option(text,pick.bind(i),o.get("blocked",false))
		var b=box.get_child(-1)
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y=84
		b.mouse_entered.connect(highlight.bind(i))
		b.mouse_exited.connect(focused_hint)
		b.focus_entered.connect(highlight.bind(i))
		answers.append(b)
		if remembered==i and not b.disabled: b.grab_focus()
	if options.size()>4:
		ui.option("다른 행동 보기    ·    %d / %d"%[1+floori(start/4.0),ceili(options.size()/4.0)],turn.bind(limit%options.size()))
	if survey_here:
		var res=ui.trip.voyage.policy.exploration.resources[int(state.planet)]
		ui.option("이 행성 탐험하기     ·     자원 %s     ·     연료 최대 +%d"%[res.name,res.rewards[-1]],ui.choose.bind(-1))
		var survey=box.get_child(-1)
		survey.add_theme_color_override("font_color",Color("ffce90"))
		explorer=survey
		survey.mouse_entered.connect(highlight.bind(-1))
		survey.mouse_exited.connect(focused_hint)
		survey.focus_entered.connect(highlight.bind(-1))
		ui.label("연료 %d    ·    떠나기 전까지 한 번만 탐험할 수 있습니다."%state.fuel,23,"ffdcab")
	more=ui.label("",23,"b4cbe4")
	focused_hint()
	if note: ui.label(note,24,"ffdcab")
	box.set_deferred("size",Vector2(965,0))
	previous_button(Vector2(98,970),"‹    다시 읽기")

func previous_button(at,text):
	var b=Button.new()
	b.flat=true
	b.text=text
	b.position=at
	b.custom_minimum_size=Vector2(190,68)
	b.add_theme_font_override("font",ui.font)
	b.add_theme_font_size_override("font_size",25)
	b.add_theme_color_override("font_color",Color("b2c6e2"))
	b.pressed.connect(ui.invoke.bind(ui.page.get_instance_id(),previous))
	ui.page.add_child(b)

func focused_hint():
	var focused=ui.get_viewport().gui_get_focus_owner()
	if focused and focused in answers: highlight(start+answers.find(focused))
	elif explorer and focused==explorer: highlight(-1)
	elif more: more.text=""

func highlight(i):
	if not is_instance_valid(more): return
	if state.node=="P03-OPEN" and i>=0:
		art.device=i
		art.queue_redraw()
	if state.node=="A2-03":
		more.text="선택 시    /    "+options[i].hint if i>=0 else ""
		more.add_theme_color_override("font_color",Color("ffd49b"))
	else:
		more.text=controls(options[i]) if i>=0 else MODES.RUN

func forward():
	if cursor+1<pages.size():
		cursor+=1
		render()

func decide():
	deciding=true
	render()

func turn(offset):
	start=offset
	remembered=-1
	render()

func previous():
	if pending>=0:
		pending=-1
	elif deciding:
		if in_cockpit:
			if cursor==0: return
			cursor-=1
		deciding=false
	elif cursor>0:
		cursor-=1
	else: return
	render()

func pick(i):
	if state.node=="A2-03":
		pending=i
		remembered=i
		render()
	else:
		ui.choose(i)
