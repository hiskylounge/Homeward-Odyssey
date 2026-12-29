extends RefCounted
const Catalog=preload("res://editor/catalog.gd")
var vault=preload("res://editor/workshop_backup.gd").new()
var active=false
var restore=false
var pending={}
var auto_prompt=false
var rows=[]
var page=0
var conflict_page=0
var mode=0
var message=""

func refresh():
	var base=vault.repo if restore else vault.local
	rows=[]
	for rel in vault.groups(base):
		if rel.begins_with(Catalog.MODES[mode]+"/"):
			rows.append([rel,vault.variants(base,rel)])
	var names=Catalog.display_names(rows.map(func(row):return row[0]))
	for row in rows: row.append(names[row[0]])
	rows.sort_custom(func(a,b):return a[2].naturalnocasecmp_to(b[2])<0)
	page=clampi(page,0,maxi(0,(rows.size()-1)/7))

func open(ui):
	vault.connect_project()
	ui.search.hide()
	active=true
	mode=ui.tab
	restore=false
	page=0
	message=""
	refresh()
	ui.queue_redraw()

func close(ui):
	active=false
	pending={}
	auto_prompt=false
	if ui.browser:
		ui.refresh_library()
		ui.search.show()
	ui.queue_redraw()

func finish(ui,result):
	message=vault.record(result,restore)
	if auto_prompt:
		ui.note+="   /   "+message
		ui.message=message
		close(ui)
	else:
		pending={}
		refresh()
	ui.queue_redraw()

func request(ui,rel="",automatic=false):
	auto_prompt=automatic
	if automatic:
		restore=false
		vault.connect_project()
	pending=vault.plan(restore,rel)
	if pending.has("error"):
		finish(ui,("복원 실패   " if restore else "백업 실패   ")+pending.error)
	elif pending.conflicts:
		conflict_page=0
		active=true
		ui.search.hide()
		ui.queue_redraw()
	else:
		execute(ui,false)

func execute(ui,confirmed):
	var job=pending
	var error=vault.apply(job,confirmed)
	var action="복원" if restore else "백업"
	if error!="":
		finish(ui,action+" 중단   ·   "+error)
		return
	if restore and ui.group!="":
		# Never leave an old in-memory draft open over a restored file.
		var previous=ProjectSettings.globalize_path(ui.group).simplify_path()
		var current=job.moves.get(previous,previous)
		var relative=current.trim_prefix(vault.local+"/")
		if job.only=="" or job.only==relative:
			var folder=Catalog.ROOT+relative
			var path=Catalog.variant(folder,ui.d.fast_speed)
			if job.snapshot.has(Catalog.variant(vault.repo.path_join(relative),ui.d.fast_speed)):
				ui.open_data(Catalog.fetch(path),folder)
			elif current!=previous: ui.group=folder
	finish(ui,"%s 완료   ·   변경 %d   /   동일 %d   /   이름 변경 %d"%[action,job.changes.size(),job.same,job.moves.size()])

func draw(ui):
	ui.draw_rect(Rect2(0,0,1920,1080),Color("091222"))
	ui.box(Rect2(72,38,1776,1004),ui.B)
	if pending:
		ui.txt(120,122,("복원" if restore else "자동 백업" if auto_prompt else "백업")+"   /   기존 파일 변경 확인",38,ui.O)
		ui.txt(120,187,"대상   "+pending.dst,23,ui.W,1620)
		ui.txt(120,248,"아래 파일과 폴더 이름이 변경됩니다. 전체 %d건   ·   새 파일 포함 %d개 복사"%[pending.conflicts.size(),pending.changes.size()],26)
		for i in mini(10,pending.conflicts.size()-10*conflict_page):
			ui.txt(140,324+52*i,pending.conflicts[i+10*conflict_page],24,ui.A,1580)
		ui.btn(120,896,135,"이전","prev")
		ui.txt(280,931,"%d / %d"%[conflict_page+1,ceili(pending.conflicts.size()/10.0)])
		ui.btn(415,896,135,"다음","next")
		ui.btn(1170,896,210,"취소","close")
		ui.btn(1410,896,340,"확인 후 덮어쓰기","confirm",true)
		return
	var action="복원" if restore else "백업"
	ui.txt(116,111,"Workshop   /   백업 및 복원",36,ui.A)
	ui.btn(786,72,290,"저장 시 자동 백업   "+("ON" if vault.settings.get("auto",false) else "OFF"),"toggle",vault.settings.get("auto",false))
	ui.btn(1100,72,245,"백업 폴더 열기","folder")
	ui.btn(1370,72,242,"전체 "+action+" · 3모드","all",true)
	ui.btn(1635,72,145,"닫기","close")
	ui.txt(116,172,vault.repo if vault.repo!="" else "본편 관리 → 프로젝트 연결에서 game 폴더를 선택하세요.",22,ui.S,1660)
	ui.txt(116,220,"최근 백업   "+vault.settings.get("backup","기록 없음"),23,ui.W,1660)
	ui.txt(116,260,"최근 복원   "+vault.settings.get("restore","기록 없음"),23,ui.S,1660)
	ui.btn(116,296,232,"작업본 → 백업","backup",not restore)
	ui.btn(360,296,232,"백업 → 복원","restore",restore)
	for i in 3: ui.btn(655+i*183,296,171,Catalog.MODES[i],"mode"+str(i),mode==i)
	ui.btn(1290,296,130,"이전","prev")
	ui.txt(1450,331,"%d / %d"%[page+1,maxi(1,ceili(rows.size()/7.0))])
	ui.btn(1635,296,145,"다음","next")
	ui.txt(116,403,"백업 폴더의 맵" if restore else "Workshop의 맵",24,ui.S)
	ui.txt(930,403,"일반   /   승인본",23,ui.S)
	ui.txt(1260,403,"고속   /   승인본",23,ui.S)
	if not rows: ui.txt(620,630,"이 모드에 "+action+"할 맵이 없습니다.",30,ui.S)
	for i in mini(7,rows.size()-7*page):
		var row=rows[page*7+i]
		var y=428+66*i
		ui.txt(116,y+35,row[2],24,ui.W,775)
		for k in 2:
			var speed=Catalog.SPEEDS[k]
			ui.txt(930+k*330,y+35,("작업본" if speed+".json" in row[1] else "—")+"   /   "+("승인" if speed+"_approved.json" in row[1] else "—"),22,ui.A)
		ui.btn(1560,y,220,"묶음 "+action,"row"+str(page*7+i))
	ui.txt(116,936,"일반·고속 작업본 및 승인본   /   변경된 파일만 복사   /   휴지통 제외   /   대상에만 있는 파일 유지",22,ui.S)
	ui.txt(116,996,message,24,ui.O,1660)

func handle(ui,e):
	var cmd=""
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE: cmd="close"
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		for b in ui.buttons:
			if b[0].has_point(e.position): cmd=b[1]; break
	if cmd=="": return
	ui.buttons=[]
	var step=1 if cmd=="next" else -1
	if pending:
		if cmd=="confirm": execute(ui,true)
		elif cmd=="close": finish(ui,("복원" if restore else "백업")+" 취소   ·   기존 파일 유지")
		elif cmd in ["prev","next"]: conflict_page=clampi(conflict_page+step,0,(pending.conflicts.size()-1)/10)
	elif cmd=="close": close(ui)
	elif cmd=="toggle":
		if not vault.configure("auto",not vault.settings.get("auto",false)): message="설정 저장 실패"
		else: message="자동 백업 설정 저장됨   ·   기존 파일 변경 시 확인합니다."
	elif cmd=="folder":
		if vault.repo!="" and DirAccess.make_dir_recursive_absolute(vault.repo)==OK: OS.shell_open(vault.repo)
		else: message="프로젝트 연결 및 폴더 권한을 확인하세요."
	elif cmd=="all": request(ui)
	elif cmd.begins_with("row"): request(ui,rows[int(cmd.substr(3))][0])
	else:
		if cmd in ["next","prev"]: page+=step
		else:
			page=0
			if cmd.begins_with("mode"): mode=int(cmd.right(1))
			if cmd in ["backup","restore"]: restore=cmd=="restore"
		refresh()
	ui.queue_redraw()
