extends Node

# Keep the original mode entry unless a campaign map is requested.
func _ready():
	var args=OS.get_cmdline_user_args()
	var index=args.find("--map-id")
	if index<0:
		get_tree().change_scene_to_file.call_deferred("res://modes/shooting/shooting.tscn")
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
