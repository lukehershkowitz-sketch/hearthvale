extends SceneTree
## Save and load round trip: grows a village, saves it, loads it into a fresh scene
## and checks that the rebuilt village saves to the same data, then keeps running.
## Run: godot --headless -s res://tests/save_test.gd

const Main := preload("res://scripts/main.gd")
const SLOT := 3


func _normal(d: Dictionary) -> Dictionary:
	var c: Dictionary = JSON.parse_string(JSON.stringify(d))
	c["meta"].erase("time")
	return c


func _diff(a, b, path := "") -> Array:
	var out: Array = []
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		for k in a:
			if not b.has(k):
				out.append(path + "/" + str(k) + " missing")
			else:
				out.append_array(_diff(a[k], b[k], path + "/" + str(k)))
	elif typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		if a.size() != b.size():
			out.append("%s size %d vs %d" % [path, a.size(), b.size()])
		else:
			for i in a.size():
				out.append_array(_diff(a[i], b[i], path + "/" + str(i)))
	elif a != b:
		out.append("%s: %s vs %s" % [path, str(a).left(60), str(b).left(60)])
	return out


func _initialize() -> void:
	Main.start_fresh = true
	Main.save_dir = "user://tests/"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for x in range(12, 37):
		main._clear_occupant(Vector2i(x, 24))
		main._set_terrain(Vector2i(x, 24), main.Tile.PATH)
	var plan := {
		Vector2i(16, 23): "woodcutter", Vector2i(18, 23): "well", Vector2i(20, 23): "sawmill",
		Vector2i(21, 23): "quarry", Vector2i(26, 23): "farm", Vector2i(29, 23): "mill",
		Vector2i(30, 23): "bakery", Vector2i(24, 25): "market",
	}
	for x in range(14, 23):
		plan[Vector2i(x, 25)] = "hut"
	for c in plan:
		main._clear_occupant(c)
		if not main._is_grass(c):
			main._set_terrain(c, main.Tile.GRASS)
		main._add_building(c, plan[c], false)
	for t in 1500:
		main._on_tick()
		for k in 4:
			main.anim_time += 0.25
			main._move_villagers(0.25)
	var walking: int = main.villagers.filter(func(v): return v["state"] == "walk").size()
	print("before: pop %d walking %d gold %d day %d" % [main.villagers.size(), walking, main.gold, main.day_num])
	var a: Dictionary = _normal(main._snapshot())
	if not main._save_to(SLOT):
		print("FAIL: could not write the save")
		quit(1)
		return
	var size: int = FileAccess.get_file_as_string(Main.save_dir + Main.SAVE_FILES[SLOT]).length()
	var saved: Dictionary = main._read_save(SLOT)
	main.queue_free()
	await process_frame

	Main.pending_load = saved
	var again = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	var b: Dictionary = _normal(again._snapshot())
	var problems: Array = _diff(a, b)
	print("save is %d KB; %d objects; %d villagers" % [size / 1024, b["objects"].size(), b["villagers"].size()])
	for p in problems.slice(0, 20):
		print("  differs ", p)
	# Workers must be linked back to their workplaces, and the village must keep going.
	var linked := 0
	for c in again.occupants:
		if again.BLD.has(again.occupants[c]["type"]):
			linked += again.occupants[c]["workers"].size()
	var with_job: int = again.villagers.filter(func(v): return v["job"] != Main.NONE).size()
	print("workers linked %d of %d" % [linked, with_job])
	for t in 300:
		again._on_tick()
		for k in 4:
			again.anim_time += 0.25
			again._move_villagers(0.25)
	print("after 300 more ticks: pop %d gold %d" % [again.villagers.size(), again.gold])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Main.save_dir + Main.SAVE_FILES[SLOT]))
	var ok: bool = problems.is_empty() and linked == with_job
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
