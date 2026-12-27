extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1280,800)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	if not image.is_empty():
		var path=OS.get_environment("SNOWREMOVER_PREVIEW")
		if path!="":image.save_png(path)
		print("Rendered viewport: ",image.get_size())
	game.sim.order(Vector2i(6,4),Vector2i(7,5))
	game.set_rate(4)
	for i in range(45):await process_frame
	print("UI and simulation run: ",game.sim.agent.status)
	quit()
