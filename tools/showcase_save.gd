extends SceneTree
## Grows a showcase village with the simulation and writes it as an autosave,
## for screenshots: godot --headless -s res://tools/showcase_save.gd
## The save lands in user://showcase/autosave.json.

func _initialize() -> void:
	load("res://scripts/main.gd").start_fresh = true
	load("res://scripts/main.gd").save_dir = "user://showcase/"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for x in range(12, 37):
		main._clear_occupant(Vector2i(x, 24))
		main._set_terrain(Vector2i(x, 24), main.Tile.PATH)
	for y in range(20, 29):
		main._clear_occupant(Vector2i(24, y))
		main._set_terrain(Vector2i(24, y), main.Tile.PATH)
	var plan := {
		Vector2i(16, 23): "woodcutter", Vector2i(18, 23): "well", Vector2i(20, 23): "sawmill",
		Vector2i(21, 23): "quarry", Vector2i(26, 23): "farm", Vector2i(29, 23): "mill",
		Vector2i(30, 23): "bakery", Vector2i(33, 23): "farm", Vector2i(25, 25): "market",
		Vector2i(23, 23): "store", Vector2i(25, 21): "well",
	}
	for x in range(14, 23):
		plan[Vector2i(x, 25)] = "hut"
	for y in [20, 21, 22, 26, 27, 28]:
		plan[Vector2i(23, y)] = "hut"
	for x in range(26, 32):
		plan[Vector2i(x, 25)] = "hut"
	for c in plan:
		main._clear_occupant(c)
		if not main._is_grass(c):
			main._set_terrain(c, main.Tile.GRASS)
		main._add_building(c, plan[c], false)
	for x in range(13, 19):
		for y in range(19, 22):
			if not main.occupants.has(Vector2i(x, y)):
				main._place_tree(Vector2i(x, y), main.Veg.OAK)
	main.gold += 2000
	for t in 3000:
		main._on_tick()
		for k in 4:
			main.anim_time += 0.25
			main._move_villagers(0.25)
	main.cam.position = main.ground.map_to_local(Vector2i(24, 24))
	main.day_time = 0.5
	main._save_to(0)
	print("showcase pop %d gold %d at %s" % [main.villagers.size(), main.gold, ProjectSettings.globalize_path("user://showcase/autosave.json")])
	quit()
