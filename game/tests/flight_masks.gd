extends SceneTree
func _init():
	var masks={}
	for n in range(1,5):
		var id="M0"+str(n)
		var image=Image.load_from_file(ProjectSettings.globalize_path("res://assets/flight/"+id+".png"))
		var bits=BitMap.new()
		bits.create_from_image_alpha(image,0.5)
		var parts=bits.opaque_to_polygons(Rect2i(Vector2i.ZERO,image.get_size()),9.0)
		var poly=parts[0]
		for part in parts:
			if part.size()>poly.size(): poly=part
		var box=Rect2(poly[0],Vector2.ZERO)
		for p in poly: box=box.expand(p)
		var points=[]
		for p in poly: points.append([int(p.x-box.position.x),int(p.y-box.position.y)])
		masks[id]={"rect":[box.position.x,box.position.y,box.size.x,box.size.y],"points":points}
		print(id,box,points.size())
	var file=FileAccess.open("res://data/flight_masks.json",FileAccess.WRITE)
	file.store_line(JSON.stringify(masks))
	file.close()
	quit()
