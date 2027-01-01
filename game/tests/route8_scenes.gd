extends SceneTree
## Exercise every signal and every action, including branches outside the standard voyage.
const Bridge = preload("res://campaign/route8/bridge.gd")
const Scenes = preload("res://campaign/route8/encounters.gd")
var errors = 0
var seen = {}
var edges = {}
var outcomes = {}
var outputs = {}
var shot_dir = OS.get_environment("HO_SCENE_CAPTURE")
var ship
var checks = 0

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	run.call_deferred()

func check(ok, label):
	checks += 1
	if not ok:
		errors += 1
		if errors < 15: printerr("FAIL ",label)

func take(name):
	if not shot_dir or outputs.has(name): return
	outputs[name] = true
	await process_frame
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	check(img.save_png(shot_dir.path_join(name+".png"))==OK,name)

func inspect(p,key):
	var m = ship.model
	var s = m.s
	if p in m.data.nodes:
		edges[p+"."+key]=true
		check(not m.source().body.is_empty(),p)
	if p=="result":
		var rec = s.journal.back()
		var memory = Scenes.memory(s,rec)
		seen[s.port]=true
		check(memory.size()==3 and memory[0]!=rec.title,[s.port,key])
		check(Scenes.recall(s,rec).length()>5,memory)
		if s.port=="05" and "water" in s.flags: check("수문" in memory[2] and "직접" not in memory[2],"gate")
		if s.port=="31": check(("인계" in memory[2])==("handed" in s.flags),"delivered")
		if s.port=="07": check(("끌어" in memory[2] or "견인한" in memory[2])==("receipt" in s.flags),"paid only on rescue")
		if s.i==8: check(("mail" in s.flags)==("keep" in s.flags),"reply")
	if p=="end":
		check(Scenes.afterword(s)[0].length()>2,"closing")
		outcomes[s.ending]=true
	if p=="black": outcomes[s.ending]=true
	if not shot_dir: return
	var scene = s.port
	if p=="route": scene = "nav%02d"%s.i
	elif p=="result": scene = "after"+s.port
	elif p in ["end","review","finish"]: scene = p+str(["진","노멀","다크"].find(s.ending))
	else: scene = p
	if outputs.has(scene): return
	ship.show_scene()
	ship.timer=1.72
	await take(scene)

func run():
	ship = Bridge.new()
	root.add_child(ship)
	ship.quiet=true
	var src = OS.get_environment("HO_CASES")
	if src.is_empty(): src="res://tests/route8_cases.json"
	var cases = JSON.parse_string(FileAccess.get_file_as_string(src)).scenarios
	var m = ship.model
	for row in cases:
		m.reset("route-"+str(int(row.id)))
		for key in row.route:
			await inspect(m.s.phase,key)
			check(m.proceed(key),[row.id,key])
		await inspect(m.s.phase,"")
	# Start from a valid prefix before the first signal of each visit.
	var prefixes = [
		"26 hello next 05 carry safe greet next 17 gift handle ok next 21 relay next 31 side look next 09 flee fall next 07 sand miss next 33 read next",
		"30 look next 03 run miss next 17 rest handle ok next 21 ignore next 32 look next 20 read next 18 hear next 04 run fall next",
		"26 hello next 03 run reach keep next 17 rest bench slip next 11 fire fail next 32 look next 09 exit next 07 save hook waive next 16 clear pass read next",
		"26 hello next 05 carry safe ask yes next 19 free next 11 copy fail next 32 look next 20 plug next 07 save hook spare watch next 16 clear pass read skip next",
		"26 read next 05 back next 17 rest leave next 21 prepare beep next 31 hit miss out solo look next 09 exit next 18 hear next 04 fly fail next"
	]
	for prefix in prefixes:
		m.reset("branch")
		for key in prefix.split(" "):
			await inspect(m.s.phase,key)
			check(m.proceed(key),[m.s.phase,key])
	for id in m.data.signals: check(id in seen,id)
	for p in m.data.nodes:
		for action in m.data.nodes[p].actions: check(p+"."+action.key in edges,[p,action.key])
	check(outcomes.size()==4,outcomes)
	print("Scenes ",seen.size()," signals, ",edges.size()," actions, ",outcomes.size()," outcomes / ",checks," checks / errors ",errors)
	quit(1 if errors else 0)
