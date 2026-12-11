extends SceneTree

func _init() -> void:
	var packed_scene := load("res://scenes/main/Main.tscn") as PackedScene
	if packed_scene == null:
		push_error("HeadlessMainSmoke: failed to load Main.tscn")
		quit(1)
		return

	var instance := packed_scene.instantiate()
	root.add_child(instance)

	# Let _ready run once (headless still triggers it synchronously).
	await get_tree().process_frame
	quit(0)

