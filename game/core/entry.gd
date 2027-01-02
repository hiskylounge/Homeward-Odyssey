extends Node

# Keep CLI map checks independent of campaign saves.
func _ready():
	var args=OS.get_cmdline_user_args()
	var index=args.find("--map-id")
	if index<0 and args.has("--voyage019"):
		var route=preload("res://campaign/voyage019/bridge.gd").new()
		route.closed.connect(func(): get_tree().quit(),CONNECT_ONE_SHOT)
		add_child(route)
		return
	if index<0 and args.has("--voyage018"):
		var route=preload("res://campaign/voyage018/bridge.gd").new()
		route.closed.connect(func(): get_tree().quit(),CONNECT_ONE_SHOT)
		add_child(route)
		return
	if index<0 and args.has("--voyage17"):
		var route=preload("res://campaign/voyage17/bridge.gd").new()
		route.closed.connect(func(): get_tree().quit(),CONNECT_ONE_SHOT)
		add_child(route)
		return
	if index<0 and args.has("--voyage6"):
		var route=preload("res://campaign/voyage6/bridge.gd").new()
		route.closed.connect(func(): get_tree().quit(),CONNECT_ONE_SHOT)
		add_child(route)
		return
	if index<0 and args.has("--voyage18"):
		var route=preload("res://campaign/voyage18/bridge.gd").new()
		route.closed.connect(func(): get_tree().quit(),CONNECT_ONE_SHOT)
		add_child(route)
		return
	if index<0 and args.has("--route8"):
		var route=preload("res://campaign/route8/bridge.gd").new()
		route.closed.connect(func(): get_tree().quit(),CONNECT_ONE_SHOT)
		add_child(route)
		return
	if index<0:
		add_child(preload("res://campaign/main.gd").new())
		return
	var player=preload("res://core/map_player.gd").new()
	add_child(player)
	player.finished.connect(func(result):
		print("CAMPAIGN RESULT ",JSON.stringify(result))
		get_tree().quit())
	var id=args[index+1].strip_edges().to_upper() if index+1<args.size() else ""
	var error=player.play_id(id)
	if error:
		printerr(error)
		get_tree().quit(2)
	else: print("CAMPAIGN PLAY ",id)
