extends Node2D
## Hearthvale — Milestone 1: isometric map, camera, roads and huts.

const TILE_SIZE := Vector2i(64, 32)
const MAP_SIZE := Vector2i(48, 48)
const SPRITE_OFFSET := Vector2(-32, -48) # 64x64 sprites: footprint diamond centre sits at (32, 48)

enum Tile { GRASS, GRASS_FLOWERS, GRASS_TUFT, ROAD, WATER, COBBLE }
enum Tool { PAN, ROAD, HUT, BULLDOZE }

const TOOL_INFO := {
	Tool.PAN: {"name": "Pan", "cost": 0, "key": "1"},
	Tool.ROAD: {"name": "Road", "cost": 2, "key": "2"},
	Tool.HUT: {"name": "Hut", "cost": 25, "key": "3"},
	Tool.BULLDOZE: {"name": "Clear", "cost": 0, "key": "4"},
}
const HUT_CAPACITY := 4
const TICK_SECONDS := 1.0
const TICKS_PER_DAY := 24
const ZOOM_LEVELS := [1.0, 2.0, 3.0, 4.0]

var tex_terrain: Texture2D = preload("res://assets/art/terrain.png")
var tex_hut: Texture2D = preload("res://assets/art/hut.png")
var tex_tree: Texture2D = preload("res://assets/art/tree.png")

var ground: TileMapLayer
var objects: Node2D
var cam: Camera2D
var cursor: Line2D
var ghost: Sprite2D

var terrain := {} # Vector2i -> Tile
var occupants := {} # Vector2i -> {"type": String, "node": Node2D, "residents": int}

var gold := 150.0
var tick := 0
var current_tool: Tool = Tool.ROAD
var zoom_index := 1
var dragging_cam := false
var painting := false
var last_painted := Vector2i(-999, -999)
var rng := RandomNumberGenerator.new()

# UI
var lbl_stats: Label
var lbl_toast: Label
var lbl_hint: Label
var tool_buttons := {}
var toast_time := 0.0


func _ready() -> void:
	rng.seed = 20261220
	_build_world()
	_build_ui()
	_generate_map()
	var timer := Timer.new()
	timer.wait_time = TICK_SECONDS
	timer.autostart = true
	timer.timeout.connect(_on_tick)
	add_child(timer)
	_select_tool(Tool.ROAD)
	_update_stats()


# ---------------------------------------------------------------- world setup

func _build_world() -> void:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE
	var src := TileSetAtlasSource.new()
	src.texture = tex_terrain
	src.texture_region_size = TILE_SIZE
	for i in 6:
		src.create_tile(Vector2i(i, 0))
	ts.add_source(src, 0)

	ground = TileMapLayer.new()
	ground.tile_set = ts
	add_child(ground)

	cursor = Line2D.new()
	cursor.width = 1.0
	cursor.closed = true
	cursor.default_color = Color(1, 1, 0.8, 0.9)
	cursor.points = PackedVector2Array([Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0)])
	add_child(cursor)

	objects = Node2D.new()
	objects.y_sort_enabled = true
	add_child(objects)

	ghost = Sprite2D.new()
	ghost.texture = tex_hut
	ghost.centered = false
	ghost.offset = SPRITE_OFFSET
	ghost.z_index = 10
	add_child(ghost)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	cam.zoom = Vector2.ONE * ZOOM_LEVELS[zoom_index]
	cam.position = ground.map_to_local(MAP_SIZE / 2)


func _generate_map() -> void:
	var water_noise := FastNoiseLite.new()
	water_noise.seed = 7
	water_noise.frequency = 0.06
	var forest_noise := FastNoiseLite.new()
	forest_noise.seed = 99
	forest_noise.frequency = 0.09
	var centre := MAP_SIZE / 2

	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var c := Vector2i(x, y)
			var near_start := c.distance_to(centre) < 6.0
			var t := Tile.GRASS
			var r := rng.randf()
			if r < 0.07:
				t = Tile.GRASS_FLOWERS
			elif r < 0.17:
				t = Tile.GRASS_TUFT
			if not near_start and water_noise.get_noise_2d(x, y) < -0.38:
				t = Tile.WATER
			_set_terrain(c, t)
			if t != Tile.WATER and not near_start:
				var f := forest_noise.get_noise_2d(x, y)
				if f > 0.22 and rng.randf() < 0.75 or rng.randf() < 0.02:
					_place_tree(c)

	# A starter road through the middle of the clearing.
	for i in range(-4, 5):
		_set_terrain(centre + Vector2i(i, 0), Tile.ROAD)


func _set_terrain(c: Vector2i, t: Tile) -> void:
	terrain[c] = t
	ground.set_cell(c, 0, Vector2i(t, 0))


func _in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < MAP_SIZE.x and c.y < MAP_SIZE.y


func _is_grass(c: Vector2i) -> bool:
	return terrain.get(c, -1) in [Tile.GRASS, Tile.GRASS_FLOWERS, Tile.GRASS_TUFT]


func _make_sprite(tex: Texture2D, c: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = SPRITE_OFFSET
	s.position = ground.map_to_local(c)
	objects.add_child(s)
	return s


func _place_tree(c: Vector2i) -> void:
	var s := _make_sprite(tex_tree, c)
	s.flip_h = rng.randf() < 0.5
	occupants[c] = {"type": "tree", "node": s, "residents": 0}


func _clear_occupant(c: Vector2i) -> void:
	if occupants.has(c):
		occupants[c]["node"].queue_free()
		occupants.erase(c)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed: _zoom(1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed: _zoom(-1)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				dragging_cam = mb.pressed
			MOUSE_BUTTON_LEFT:
				if current_tool == Tool.PAN:
					dragging_cam = mb.pressed
				elif mb.pressed:
					painting = true
					last_painted = Vector2i(-999, -999)
					_apply_tool(_mouse_cell())
				else:
					painting = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if dragging_cam:
			cam.position -= mm.relative / cam.zoom
			_clamp_camera()
		elif painting and current_tool in [Tool.ROAD, Tool.BULLDOZE]:
			_apply_tool(_mouse_cell())
	elif event is InputEventScreenDrag and current_tool == Tool.PAN:
		cam.position -= (event as InputEventScreenDrag).relative / cam.zoom
		_clamp_camera()
	elif event is InputEventMagnifyGesture:
		_zoom(1 if (event as InputEventMagnifyGesture).factor > 1.0 else -1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_1, KEY_ESCAPE: _select_tool(Tool.PAN)
			KEY_2: _select_tool(Tool.ROAD)
			KEY_3: _select_tool(Tool.HUT)
			KEY_4: _select_tool(Tool.BULLDOZE)
			KEY_EQUAL, KEY_KP_ADD: _zoom(1)
			KEY_MINUS, KEY_KP_SUBTRACT: _zoom(-1)


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): dir.y += 1
	if dir != Vector2.ZERO:
		cam.position += dir.normalized() * 600.0 * delta / cam.zoom.x
		_clamp_camera()

	_update_cursor()

	if toast_time > 0.0:
		toast_time -= delta
		lbl_toast.modulate.a = clampf(toast_time, 0.0, 1.0)


func _zoom(step: int) -> void:
	zoom_index = clampi(zoom_index + step, 0, ZOOM_LEVELS.size() - 1)
	cam.zoom = Vector2.ONE * ZOOM_LEVELS[zoom_index]


func _clamp_camera() -> void:
	var a := ground.map_to_local(Vector2i(0, 0))
	var b := ground.map_to_local(Vector2i(MAP_SIZE.x, 0))
	var c := ground.map_to_local(Vector2i(0, MAP_SIZE.y))
	var d := ground.map_to_local(MAP_SIZE)
	cam.position.x = clampf(cam.position.x, c.x, b.x)
	cam.position.y = clampf(cam.position.y, a.y, d.y)


func _mouse_cell() -> Vector2i:
	return ground.local_to_map(ground.get_local_mouse_position())


func _update_cursor() -> void:
	var c := _mouse_cell()
	var visible_cell := _in_map(c) and current_tool != Tool.PAN
	cursor.visible = visible_cell
	ghost.visible = visible_cell and current_tool == Tool.HUT
	if not visible_cell:
		return
	var pos := ground.map_to_local(c)
	cursor.position = pos
	var ok := _can_apply(c) == ""
	cursor.default_color = Color(0.6, 1, 0.6, 0.95) if ok else Color(1, 0.45, 0.4, 0.95)
	if ghost.visible:
		ghost.position = pos
		ghost.modulate = Color(0.75, 1, 0.75, 0.7) if ok else Color(1, 0.5, 0.5, 0.55)


# ---------------------------------------------------------------- tools

## Returns "" when the tool can be used on cell c, otherwise the reason it cannot.
func _can_apply(c: Vector2i) -> String:
	if not _in_map(c):
		return "Outside the valley"
	var cost: int = TOOL_INFO[current_tool]["cost"]
	match current_tool:
		Tool.ROAD:
			if terrain.get(c) == Tile.ROAD: return "Already a road"
			if terrain.get(c) == Tile.WATER: return "Can't build on water"
			if occupants.has(c) and occupants[c]["type"] != "tree": return "Something is built here"
		Tool.HUT:
			if not _is_grass(c): return "Huts need grassy ground"
			if occupants.has(c) and occupants[c]["type"] != "tree": return "Something is built here"
			if not _next_to_road(c): return "Huts need a road beside them"
		Tool.BULLDOZE:
			if not occupants.has(c) and terrain.get(c) != Tile.ROAD: return "Nothing to clear"
	if gold < cost:
		return "Not enough gold"
	return ""


func _apply_tool(c: Vector2i) -> void:
	if c == last_painted:
		return
	last_painted = c
	var why := _can_apply(c)
	if why != "":
		# Only nag on single clicks; dragging over invalid cells is normal.
		if not (painting and current_tool in [Tool.ROAD, Tool.BULLDOZE] and why in ["Already a road", "Nothing to clear"]):
			_toast(why)
		return
	gold -= TOOL_INFO[current_tool]["cost"]
	match current_tool:
		Tool.ROAD:
			_clear_occupant(c)
			_set_terrain(c, Tile.ROAD)
		Tool.HUT:
			_clear_occupant(c)
			var s := _make_sprite(tex_hut, c)
			occupants[c] = {"type": "hut", "node": s, "residents": 0}
			_pop(s)
		Tool.BULLDOZE:
			if occupants.has(c):
				if occupants[c]["type"] == "hut":
					gold += 10
				_clear_occupant(c)
			elif terrain.get(c) == Tile.ROAD:
				gold += 1
				_set_terrain(c, Tile.GRASS)
	_update_stats()


func _next_to_road(c: Vector2i) -> bool:
	for n in ground.get_surrounding_cells(c):
		if terrain.get(n) == Tile.ROAD:
			return true
	return false


func _pop(node: Node2D) -> void:
	node.scale = Vector2(1.25, 0.7)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(0.9, 1.12), 0.08)
	tw.tween_property(node, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- simulation

func _on_tick() -> void:
	tick += 1
	for c in occupants:
		var o: Dictionary = occupants[c]
		if o["type"] != "hut":
			continue
		if _next_to_road(c) and o["residents"] < HUT_CAPACITY and rng.randf() < 0.3:
			o["residents"] += 1
			_float_text(ground.map_to_local(c) + Vector2(0, -52), "+1")
	gold += population() * 0.25
	_update_stats()


func population() -> int:
	var p := 0
	for c in occupants:
		p += int(occupants[c]["residents"])
	return p


func _float_text(at: Vector2, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	l.add_theme_color_override("font_outline_color", Color(0.11, 0.1, 0.13))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_font_size_override("font_size", 12)
	l.position = at - Vector2(8, 0)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 18, 1.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var theme := Theme.new()
	theme.default_font_size = 18
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.17, 0.12, 0.1, 0.88)
	panel_style.border_color = Color(0.83, 0.61, 0.23)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(8)
	theme.set_stylebox("panel", "PanelContainer", panel_style)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	layer.add_child(root)

	var top := PanelContainer.new()
	top.position = Vector2(12, 12)
	root.add_child(top)
	lbl_stats = Label.new()
	top.add_child(lbl_stats)

	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 12
	root.add_child(bottom)
	var vb := VBoxContainer.new()
	bottom.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	for t in [Tool.PAN, Tool.ROAD, Tool.HUT, Tool.BULLDOZE]:
		var info: Dictionary = TOOL_INFO[t]
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110, 40)
		var cost_text := "" if info["cost"] == 0 else "  %dg" % info["cost"]
		b.text = "%s %s%s" % [info["key"], info["name"], cost_text]
		b.pressed.connect(_select_tool.bind(t))
		hb.add_child(b)
		tool_buttons[t] = b
	lbl_hint = Label.new()
	lbl_hint.add_theme_font_size_override("font_size", 13)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.modulate = Color(1, 0.9, 0.75, 0.8)
	vb.add_child(lbl_hint)

	lbl_toast = Label.new()
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl_toast.position.y = 70
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_color_override("font_color", Color(1, 0.85, 0.6))
	lbl_toast.add_theme_color_override("font_outline_color", Color(0.11, 0.1, 0.13))
	lbl_toast.add_theme_constant_override("outline_size", 6)
	lbl_toast.modulate.a = 0.0
	root.add_child(lbl_toast)


func _select_tool(t: Tool) -> void:
	current_tool = t
	for k in tool_buttons:
		tool_buttons[k].set_pressed_no_signal(k == t)
	match t:
		Tool.PAN: lbl_hint.text = "Drag to move around · scroll or +/− to zoom · WASD also pans"
		Tool.ROAD: lbl_hint.text = "Click and drag to lay dirt roads · right-drag pans"
		Tool.HUT: lbl_hint.text = "Place huts next to a road; villagers move in over time"
		Tool.BULLDOZE: lbl_hint.text = "Click and drag to clear trees, roads and buildings"


func _update_stats() -> void:
	var huts := 0
	for c in occupants:
		if occupants[c]["type"] == "hut":
			huts += 1
	lbl_stats.text = "Day %d   ·   Gold %d   ·   Villagers %d   ·   Huts %d" % [tick / TICKS_PER_DAY + 1, int(gold), population(), huts]


func _toast(text: String) -> void:
	lbl_toast.text = text
	toast_time = 2.0
	lbl_toast.modulate.a = 1.0
