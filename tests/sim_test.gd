extends SceneTree
## Headless economy check: builds a small village in code and runs the simulation.
## Run: godot --headless -s res://tests/sim_test.gd

func _initialize() -> void:
	load("res://scripts/main.gd").start_fresh = true
	load("res://scripts/main.gd").save_dir = "user://tests/"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for x in range(12, 37):
		main._clear_occupant(Vector2i(x, 24))
		main._set_terrain(Vector2i(x, 24), main.Tile.PATH)
	var plan := {
		Vector2i(16, 23): "woodcutter", Vector2i(18, 23): "well", Vector2i(20, 23): "sawmill",
		Vector2i(21, 23): "quarry", Vector2i(26, 23): "farm", Vector2i(29, 23): "mill",
		Vector2i(30, 23): "bakery", Vector2i(33, 23): "farm", Vector2i(24, 25): "market",
	}
	for x in range(14, 23):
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
	for t in 2400:
		main._on_tick()
		for k in 4:
			main.anim_time += 0.25
			main._move_villagers(0.25)
		if t % 300 == 299:
			var levels := [0, 0, 0]
			for c in main.occupants:
				if main.occupants[c]["type"] == "hut":
					levels[main.occupants[c]["level"] - 1] += 1
			print("tick %d pop %d gold %d stock %s houses %s unlocked %d" % [t + 1, main.villagers.size(), main.gold, main.stock, levels, main.unlocked.size()])
	quit()
