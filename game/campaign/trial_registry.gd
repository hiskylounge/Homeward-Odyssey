extends RefCounted
# Short in-memory courses. Published tutorial maps never pass through this adapter.
const Workspace=preload("res://editor/workspace.gd")
const DURATION=15
var fallback

func _init(config={}):
	fallback=config

func lookup(id):
	var mode=Workspace.Modes.find(id.get_slice("_",0))
	if mode<0 or id!=Workspace.Modes[mode]+"_TRIAL": return {}
	var source=Workspace.new()
	var template_id=2 if mode==1 else 1
	if mode==1 and int(fallback.get("template",2)) in [4,5]: template_id=4
	var data=source.template(mode,template_id,false)
	var speed=1920.0/source.cfg.values.normal
	source.free()
	data.duration=DURATION
	match mode:
		0:
			data.seconds=DURATION
			data.timed_edit=true
			data.groups=[{"id":"G01","kind":"single"},{"id":"G02","kind":"single"}]
			data.items=[{"id":"O01","group":"G01","type":"S01","x":3600},{"id":"O02","group":"G02","type":"S01","x":6600}]
		1:
			data.normal=data.normal.filter(func(row):return row[0]<(DURATION-1)*speed)
			for row in data.normal:
				row[2]=540
				if fallback.get("invert",false): row[1]=1080-row[1]
		2:
			data.normal.rocks=data.normal.rocks.slice(0,5)
	return {"data":data}
