extends SceneTree
# usage: -s res://tests/shot.gd -- <scene> <out.png> [frames]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var sc: Node = load(a[0]).instantiate()
	root.add_child(sc)
	var n := int(a[2]) if a.size() > 2 else 90
	for i in n:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(a[1])
	print("saved ", a[1], " ", img.get_size())
	quit()
