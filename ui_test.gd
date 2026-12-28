extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	if not OS.has_environment("SNOWREMOVER_TEST_SAVE"):
		OS.set_environment("SNOWREMOVER_TEST_SAVE","user://snowremover-ui-test.json")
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
	game.refresh()
	game.open_queue()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var queue_preview=OS.get_environment("SNOWREMOVER_PREVIEW")
	if queue_preview!="":root.get_texture().get_image().save_png(queue_preview+".queue.png")
	if game.queue_list.item_count!=game.sim.jobs.size():
		printerr("Queue UI does not match queued orders")
		quit(1)
		return
	print("Queue list renders ",game.queue_list.item_count," orders")
	game.queue_dialog.hide()
	game.set_rate(4)
	for i in range(45):await process_frame
	game.autosave_elapsed=game.AUTOSAVE_SECONDS
	await process_frame
	var restored=game.Sim.new()
	if not restored.load_game() or restored.jobs.size()!=game.sim.jobs.size():
		printerr("Periodic autosave failed")
		quit(1)
		return
	print("Periodic autosave verified")
	var second=load("res://main.tscn").instantiate()
	root.add_child(second)
	if second.sim.jobs.size()!=restored.jobs.size() or second.sim.money!=restored.money or second.rate!=0:
		printerr("Automatic startup load failed")
		quit(1)
		return
	print("Startup reload verified")
	second.queue_free()
	print("UI and simulation run: ",game.sim.agent.status)
	quit()
