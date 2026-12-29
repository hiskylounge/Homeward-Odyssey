extends RefCounted
# In-memory templates for previews and unassigned Act I links.
const Workspace = preload("res://editor/workspace.gd")
var fallback

func _init(config={}):
	fallback=config

func lookup(id):
	var mode=Workspace.Modes.find(id.get_slice("_",0))
	if mode<0 or id!=Workspace.Modes[mode]+"_TRIAL": return {}
	var source=Workspace.new()
	var data=source.template(mode,int(fallback.get("template",1)),false)
	var speed=1920.0/source.cfg.values.normal
	source.free()
	if not fallback.is_empty():
		data.duration=int(fallback.seconds)
		if mode==0:
			data.seconds=data.duration
			data.timed_edit=true
		else:
			# Keep only the opening stretch, leaving clearance at the finish.
			var limit=(data.duration-1)*speed
			data.normal=data.normal.filter(func(row):return row[0]<limit)
			if fallback.get("invert",false):
				for row in data.normal: row[1]=1080-row[1]
	return {"data":data}
