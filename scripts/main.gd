extends Node2D
## Hearthvale: isometric map, camera, roads, huts, villagers moving in.
## Style pass: block terrain with cliffs, mixed vegetation, hut variants,
## props, shadows, chimney smoke, swaying trees and a pixel-font UI.

const TILE_SIZE := Vector2i(64, 32)
const MAP_SIZE := Vector2i(48, 48)
const SPRITE_OFFSET := Vector2(-32, -48) # 64x64 sprites: ground point at (32, 48)
const PROP_OFFSET := Vector2(-16, -26) # 32x32 props: ground point at (16, 26)

enum Tile { GRASS, GRASS_FLOWERS, GRASS_TUFT, GRASS_CLOVER, PATH, WATER, COBBLE }
enum Tool { PAN, ROAD, HUT, BULLDOZE }
enum Veg { OAK, AUTUMN, CYPRESS, PINE, BUSH, BIRCH, ROCKS, STUMP, PUMPKINS }
enum Prop { CRATE, BARREL, SACKS, HAY, LOGS, TORCH, BANNER, SIGNPOST, BENCH, BUCKET, POTS, CAMPFIRE, ROCKS, LANTERN, FLOWERS, FENCE }

const TOOL_INFO := {
	Tool.PAN: {"name": "Look", "cost": 0, "key": "1", "icon": 4},
	Tool.ROAD: {"name": "Path", "cost": 2, "key": "2", "icon": 5},
	Tool.HUT: {"name": "Hut", "cost": 25, "key": "3", "icon": 3},
	Tool.BULLDOZE: {"name": "Clear", "cost": 0, "key": "4", "icon": 6},
}
const HUT_CAPACITY := 4
const TICK_SECONDS := 1.0
const TICKS_PER_DAY := 24
const ZOOM_LEVELS := [1.0, 2.0, 3.0, 4.0]
const DECOR_PROPS := [Prop.CRATE, Prop.BARREL, Prop.SACKS, Prop.HAY, Prop.LOGS, Prop.BENCH, Prop.BUCKET, Prop.POTS, Prop.FLOWERS, Prop.FLOWERS, Prop.BARREL, Prop.LANTERN]
const STILL_VEG := [Veg.ROCKS, Veg.STUMP, Veg.PUMPKINS]

# Palette colours used in code.
const C_OUTLINE := Color("1d1922")
const C_WOOD_DARK := Color("3b2620")
const C_WOOD := Color("5c3b2b")
const C_GOLD := Color("d39b3a")
const C_PARCHMENT := Color("efe5cc")
const C_CREAM := Color("f3d27a")

var tex_terrain: Texture2D = preload("res://assets/art/terrain_blocks.png")
var tex_veg: Texture2D = preload("res://assets/art/vegetation.png")
var tex_nature_b: Texture2D = preload("res://assets/art/nature_b.png")
var tex_huts: Texture2D = preload("res://assets/art/huts_v2.png")
var tex_props: Texture2D = preload("res://assets/art/props_v2.png")
var tex_icons: Texture2D = preload("res://assets/art/ui_icons.png")
var font_regular: FontFile = preload("res://assets/fonts/jersey-10-latin-400-normal.woff2")
var font_title: FontFile = preload("res://assets/fonts/jacquard-12-latin-400-normal.woff2")

var ground: TileMapLayer
var objects: Node2D
var cam: Camera2D
var cursor: Line2D
var ghost: Sprite2D
var tex_shadow: Texture2D
var tex_pixel: Texture2D
var sway_material: ShaderMaterial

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
var lbl_day: Label
var lbl_gold: Label
var lbl_pop: Label
var lbl_huts: Label
var lbl_toast: Label
var lbl_hint: Label
var tool_buttons := {}
var toast_time := 0.0


func _ready() -> void:
	rng.seed = 20261220
	for f in [font_regular, font_title]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_make_textures()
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


# ---------------------------------------------------------------- generated textures

func _make_textures() -> void:
	# A soft pixel shadow: an ellipse with a darker core, drawn with whole pixels.
	var img := Image.create(44, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 44:
			var dx := (x - 21.5) / 22.0
			var dy := (y - 7.5) / 8.0
			var d := dx * dx + dy * dy
			if d < 0.45:
				img.set_pixel(x, y, Color(0.08, 0.06, 0.12, 0.34))
			elif d < 1.0:
				img.set_pixel(x, y, Color(0.08, 0.06, 0.12, 0.2))
	tex_shadow = ImageTexture.create_from_image(img)

	var px := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	px.fill(Color.WHITE)
	tex_pixel = ImageTexture.create_from_image(px)

	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
// Gentle wind sway: the top of the sprite moves, the base stays put.
uniform float strength = 1.2;
uniform float phase = 0.0;
void vertex() {
	float h = 1.0 - UV.y;
	VERTEX.x += round(sin(TIME * 1.3 + phase) * strength * h * h * 2.0) * 0.5;
}
"""
	sway_material = ShaderMaterial.new()
	sway_material.shader = sh


# ---------------------------------------------------------------- world setup

func _build_world() -> void:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE
	var src := TileSetAtlasSource.new()
	src.texture = tex_terrain
	src.texture_region_size = Vector2i(64, 48)
	for i in 7:
		src.create_tile(Vector2i(i, 0))
		# Blocks are 48px tall: the top diamond is the upper 32px, earth sides below.
		src.get_tile_data(Vector2i(i, 0), 0).texture_origin = Vector2i(0, -8)
	ts.add_source(src, 0)

	ground = TileMapLayer.new()
	ground.tile_set = ts
	ground.y_sort_enabled = true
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
	ghost.texture = tex_huts
	ghost.region_enabled = true
	ghost.region_rect = Rect2(0, 0, 64, 64)
	ghost.centered = false
	ghost.offset = SPRITE_OFFSET
	ghost.z_index = 10
	add_child(ghost)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	cam.zoom = Vector2.ONE * ZOOM_LEVELS[zoom_index]
	cam.position = ground.map_to_local(MAP_SIZE / 2)

	# Warm late-afternoon grade over the world (UI is on its own layer).
	var grade := CanvasModulate.new()
	grade.color = Color(1.0, 0.97, 0.9)
	add_child(grade)


func _generate_map() -> void:
	var water_noise := FastNoiseLite.new()
	water_noise.seed = 7
	water_noise.frequency = 0.06
	var forest_noise := FastNoiseLite.new()
	forest_noise.seed = 99
	forest_noise.frequency = 0.09
	var meadow_noise := FastNoiseLite.new()
	meadow_noise.seed = 3
	meadow_noise.frequency = 0.15
	var centre := MAP_SIZE / 2

	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var c := Vector2i(x, y)
			var near_start := c.distance_to(centre) < 6.0
			var t := Tile.GRASS
			var r := rng.randf()
			var m := meadow_noise.get_noise_2d(x, y)
			if m > 0.35 and r < 0.35:
				t = Tile.GRASS_FLOWERS
			elif r < 0.04:
				t = Tile.GRASS_FLOWERS
			elif r < 0.16:
				t = Tile.GRASS_TUFT
			if not near_start and water_noise.get_noise_2d(x, y) < -0.38:
				t = Tile.WATER
			_set_terrain(c, t)
			if t == Tile.WATER or near_start:
				continue
			var f := forest_noise.get_noise_2d(x, y)
			if f > 0.22 and rng.randf() < 0.8:
				_place_tree(c, _pick_forest_tree(f))
			elif f > 0.12 and rng.randf() < 0.08:
				_place_tree(c, Veg.STUMP if rng.randf() < 0.5 else Veg.BUSH)
			elif rng.randf() < 0.035:
				_place_tree(c, [Veg.BUSH, Veg.OAK, Veg.AUTUMN, Veg.CYPRESS, Veg.BIRCH, Veg.BIRCH][rng.randi() % 6])
			elif rng.randf() < 0.012:
				_place_tree(c, Veg.ROCKS)

	# A starter path through the middle of the clearing, with a little camp.
	for i in range(-4, 5):
		_set_terrain(centre + Vector2i(i, 0), Tile.PATH)
	_place_prop(centre + Vector2i(-5, 1), Prop.SIGNPOST, Vector2(0.4, -0.2))
	_place_prop(centre + Vector2i(1, 2), Prop.CAMPFIRE, Vector2.ZERO)
	_place_prop(centre + Vector2i(2, 2), Prop.LOGS, Vector2(-0.5, 0))
	_place_prop(centre + Vector2i(0, -1), Prop.BANNER, Vector2(0, 0.4))
	_place_prop(centre + Vector2i(4, -1), Prop.TORCH, Vector2(0, 0.5))
	_place_prop(centre + Vector2i(-3, -1), Prop.TORCH, Vector2(0, 0.5))


func _pick_forest_tree(density: float) -> Veg:
	var r := rng.randf()
	if density > 0.45:
		return Veg.PINE if r < 0.55 else Veg.OAK
	if r < 0.42: return Veg.OAK
	if r < 0.55: return Veg.AUTUMN
	if r < 0.7: return Veg.PINE
	if r < 0.8: return Veg.BIRCH
	if r < 0.88: return Veg.CYPRESS
	return Veg.BUSH


func _set_terrain(c: Vector2i, t: Tile) -> void:
	terrain[c] = t
	ground.set_cell(c, 0, Vector2i(t, 0))


func _in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < MAP_SIZE.x and c.y < MAP_SIZE.y


func _is_grass(c: Vector2i) -> bool:
	return terrain.get(c, -1) in [Tile.GRASS, Tile.GRASS_FLOWERS, Tile.GRASS_TUFT, Tile.GRASS_CLOVER]


## A sprite cut from an atlas, standing on cell c (optionally nudged), with a ground shadow.
func _make_sprite(tex: Texture2D, region: Rect2, offset: Vector2, c: Vector2i, nudge := Vector2.ZERO, shadow_scale := 1.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.region_enabled = true
	s.region_rect = region
	s.centered = false
	s.offset = offset
	s.position = ground.map_to_local(c) + nudge
	if shadow_scale > 0.0:
		var sh := Sprite2D.new()
		sh.texture = tex_shadow
		sh.show_behind_parent = true
		sh.scale = Vector2(shadow_scale, shadow_scale)
		sh.position = Vector2(3, 1) * shadow_scale
		s.add_child(sh)
	objects.add_child(s)
	return s


func _place_tree(c: Vector2i, kind: Veg) -> void:
	var nudge := Vector2(rng.randi_range(-5, 5), rng.randi_range(-2, 3))
	var tex := tex_veg if kind < Veg.BIRCH else tex_nature_b
	var slot := kind if kind < Veg.BIRCH else kind - Veg.BIRCH
	var shadow := 0.75
	if kind in [Veg.BUSH, Veg.STUMP, Veg.PUMPKINS]: shadow = 0.5
	elif kind == Veg.ROCKS: shadow = 0.8
	var s := _make_sprite(tex, Rect2(slot * 64, 0, 64, 64), SPRITE_OFFSET, c, nudge, shadow)
	s.flip_h = kind != Veg.PINE and rng.randf() < 0.3
	if kind not in STILL_VEG:
		s.material = sway_material.duplicate()
		(s.material as ShaderMaterial).set_shader_parameter("phase", rng.randf() * TAU)
		(s.material as ShaderMaterial).set_shader_parameter("strength", 0.6 if kind == Veg.BUSH else 1.2)
	occupants[c] = {"type": "tree", "node": s, "residents": 0}


func _place_prop(c: Vector2i, kind: Prop, toward: Vector2) -> void:
	var nudge := toward * 10.0 + Vector2(rng.randi_range(-3, 3), rng.randi_range(-2, 2))
	var s := _make_sprite(tex_props, Rect2(kind * 32, 0, 32, 32), PROP_OFFSET, c, nudge.round(), 0.35)
	occupants[c] = {"type": "decor", "node": s, "residents": 0}
	if kind in [Prop.TORCH, Prop.CAMPFIRE]:
		_add_embers(s, Vector2(0, -24) if kind == Prop.TORCH else Vector2(0, -12), 4 if kind == Prop.TORCH else 8)
	_pop(s)


func _add_embers(parent: Node2D, at: Vector2, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.texture = tex_pixel
	p.position = at
	p.amount = amount
	p.lifetime = 1.1
	p.local_coords = false
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(3, 1)
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(3, -8)
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 14.0
	var grad := Gradient.new()
	grad.set_color(0, Color("ffe08a"))
	grad.add_point(0.4, Color("f6a23a"))
	grad.set_color(2, Color(Color("a3301f"), 0.0))
	p.color_ramp = grad
	parent.add_child(p)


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
	if terrain.get(c) == Tile.WATER:
		pos.y += 6
	cursor.position = pos
	var ok := _can_apply(c) == ""
	cursor.default_color = Color(0.75, 1, 0.6, 0.95) if ok else Color(1, 0.45, 0.4, 0.95)
	if ghost.visible:
		ghost.position = pos
		ghost.modulate = Color(0.8, 1, 0.75, 0.75) if ok else Color(1, 0.5, 0.5, 0.55)


# ---------------------------------------------------------------- tools

## Returns "" when the tool can be used on cell c, otherwise the reason it cannot.
func _can_apply(c: Vector2i) -> String:
	if not _in_map(c):
		return "Outside the valley"
	var cost: int = TOOL_INFO[current_tool]["cost"]
	var blocked: bool = occupants.has(c) and occupants[c]["type"] == "hut"
	match current_tool:
		Tool.ROAD:
			if terrain.get(c) == Tile.PATH: return "Already a path"
			if terrain.get(c) == Tile.WATER: return "Can't build on water"
			if blocked: return "Something is built here"
		Tool.HUT:
			if not _is_grass(c): return "Huts need grassy ground"
			if blocked: return "Something is built here"
			if not _next_to_road(c): return "Huts need a path beside them"
		Tool.BULLDOZE:
			if not occupants.has(c) and terrain.get(c) != Tile.PATH: return "Nothing to clear"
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
		if not (painting and current_tool in [Tool.ROAD, Tool.BULLDOZE] and why in ["Already a path", "Nothing to clear"]):
			_toast(why)
		return
	gold -= TOOL_INFO[current_tool]["cost"]
	match current_tool:
		Tool.ROAD:
			_clear_occupant(c)
			_set_terrain(c, Tile.PATH)
			_dust(ground.map_to_local(c), Color("c2a27a"))
		Tool.HUT:
			_clear_occupant(c)
			_build_hut(c)
		Tool.BULLDOZE:
			if occupants.has(c):
				if occupants[c]["type"] == "hut":
					gold += 10
				_clear_occupant(c)
			elif terrain.get(c) == Tile.PATH:
				gold += 1
				_set_terrain(c, Tile.GRASS)
			_dust(ground.map_to_local(c), Color("94683f"))
	_update_stats()


func _build_hut(c: Vector2i) -> void:
	var variant := rng.randi() % 4
	var s := _make_sprite(tex_huts, Rect2(variant * 64, 0, 64, 64), SPRITE_OFFSET, c, Vector2.ZERO, 1.05)
	occupants[c] = {"type": "hut", "node": s, "residents": 0}
	_pop(s)
	_dust(ground.map_to_local(c), Color("c2a27a"))
	# Chimney smoke, starting once someone lives there.
	var smoke := CPUParticles2D.new()
	smoke.texture = tex_pixel
	smoke.position = SPRITE_OFFSET + Vector2(19, 0)
	smoke.amount = 7
	smoke.lifetime = 2.6
	smoke.emitting = false
	smoke.local_coords = false
	smoke.direction = Vector2(0.35, -1)
	smoke.spread = 12.0
	smoke.gravity = Vector2(4, -6)
	smoke.initial_velocity_min = 5.0
	smoke.initial_velocity_max = 9.0
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(0.92, 0.9, 0.88, 0.75))
	grad.set_color(1, Color(0.8, 0.8, 0.85, 0.0))
	smoke.color_ramp = grad
	smoke.name = "Smoke"
	s.add_child(smoke)
	# A little clutter around the house, on free grass next to it.
	var spots: Array = []
	for n in ground.get_surrounding_cells(c):
		if _is_grass(n) and not occupants.has(n):
			spots.append(n)
	spots.shuffle()
	var count := mini(spots.size(), rng.randi_range(0, 2))
	for i in count:
		var n: Vector2i = spots[i]
		var toward := (ground.map_to_local(c) - ground.map_to_local(n)).normalized()
		_place_prop(n, DECOR_PROPS[rng.randi() % DECOR_PROPS.size()], toward)


func _next_to_road(c: Vector2i) -> bool:
	for n in ground.get_surrounding_cells(c):
		if terrain.get(n) == Tile.PATH:
			return true
	return false


func _pop(node: Node2D) -> void:
	node.scale = Vector2(1.25, 0.7)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(0.9, 1.12), 0.08)
	tw.tween_property(node, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _dust(at: Vector2, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.texture = tex_pixel
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 14
	p.lifetime = 0.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(20, 6)
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.gravity = Vector2(0, 60)
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 35.0
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	p.color_ramp = grad
	p.z_index = 5
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


# ---------------------------------------------------------------- simulation

func _on_tick() -> void:
	tick += 1
	for c in occupants:
		var o: Dictionary = occupants[c]
		if o["type"] != "hut":
			continue
		if _next_to_road(c) and o["residents"] < HUT_CAPACITY and rng.randf() < 0.3:
			o["residents"] += 1
			(o["node"].get_node("Smoke") as CPUParticles2D).emitting = true
			_float_text(ground.map_to_local(c) + Vector2(0, -60), "+1")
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
	l.add_theme_font_override("font", font_regular)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", C_CREAM)
	l.add_theme_color_override("font_outline_color", C_OUTLINE)
	l.add_theme_constant_override("outline_size", 4)
	l.scale = Vector2(0.5, 0.5)
	l.position = at - Vector2(6, 0)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 18, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- UI

func _icon(index: int, size := 32) -> TextureRect:
	var at := AtlasTexture.new()
	at.atlas = tex_icons
	at.region = Rect2(index * 16, 0, 16, 16)
	var tr := TextureRect.new()
	tr.texture = at
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _box(bg: Color, border: Color, width := 3, margin := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.set_content_margin_all(margin)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_offset = Vector2(0, 4)
	sb.shadow_size = 0
	return sb


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	# Soft vignette framing the scene.
	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = Shader.new()
	vm.shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 d = UV - 0.5;
	float v = smoothstep(0.42, 0.85, length(d * vec2(1.0, 1.25)));
	COLOR = vec4(0.07, 0.04, 0.1, v * 0.55);
}
"""
	vignette.material = vm
	layer.add_child(vignette)

	var theme := Theme.new()
	theme.default_font = font_regular
	theme.default_font_size = 20
	theme.set_stylebox("panel", "PanelContainer", _box(Color("2a1c17e8"), C_GOLD.darkened(0.15), 3, 10))
	theme.set_color("font_color", "Label", C_PARCHMENT)
	theme.set_color("font_outline_color", "Label", C_OUTLINE)
	theme.set_constant("outline_size", "Label", 0)
	var btn_normal := _box(Color("5c3b2b"), Color("3b2620"), 3, 6)
	var btn_hover := _box(Color("83573a"), Color("3b2620"), 3, 6)
	var btn_pressed := _box(Color("c99a45"), C_OUTLINE, 3, 6)
	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("hover_pressed", "Button", btn_pressed)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", C_PARCHMENT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", C_OUTLINE)
	theme.set_color("font_hover_pressed_color", "Button", C_OUTLINE)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	layer.add_child(root)

	# Top-left: village name and stats with icons.
	var top := PanelContainer.new()
	top.position = Vector2(14, 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top.add_child(top_row)
	var title := Label.new()
	title.text = "Hearthvale"
	title.add_theme_font_override("font", font_title)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", C_CREAM)
	top_row.add_child(title)
	var sep := ColorRect.new()
	sep.color = C_GOLD.darkened(0.3)
	sep.custom_minimum_size = Vector2(3, 28)
	top_row.add_child(sep)
	lbl_day = _stat(top_row, 2)
	lbl_gold = _stat(top_row, 0)
	lbl_pop = _stat(top_row, 1)
	lbl_huts = _stat(top_row, 3)

	# Bottom: build bar.
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 14
	root.add_child(bottom)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	bottom.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	for t in [Tool.PAN, Tool.ROAD, Tool.HUT, Tool.BULLDOZE]:
		var info: Dictionary = TOOL_INFO[t]
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(124, 48)
		b.pressed.connect(_select_tool.bind(t))
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		b.add_child(row)
		row.add_child(_icon(info["icon"], 32))
		var lbl := Label.new()
		lbl.text = info["name"] if info["cost"] == 0 else "%s %d" % [info["name"], info["cost"]]
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		if info["cost"] > 0:
			row.add_child(_icon(0, 16))
		var key := Label.new()
		key.text = info["key"]
		key.add_theme_font_size_override("font_size", 10)
		key.modulate = Color(1, 1, 1, 0.55)
		key.position = Vector2(6, 2)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(key)
		hb.add_child(b)
		tool_buttons[t] = {"button": b, "label": lbl}
	lbl_hint = Label.new()
	lbl_hint.add_theme_font_size_override("font_size", 20)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.modulate = Color(1, 0.92, 0.8, 0.75)
	vb.add_child(lbl_hint)

	lbl_toast = Label.new()
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl_toast.position.y = 84
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_font_override("font", font_regular)
	lbl_toast.add_theme_font_size_override("font_size", 30)
	lbl_toast.add_theme_color_override("font_color", Color("eaa173"))
	lbl_toast.add_theme_color_override("font_outline_color", C_OUTLINE)
	lbl_toast.add_theme_constant_override("outline_size", 8)
	lbl_toast.modulate.a = 0.0
	root.add_child(lbl_toast)


func _stat(parent: Control, icon_index: int) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	row.add_child(_icon(icon_index, 32))
	var l := Label.new()
	l.add_theme_font_override("font", font_regular)
	l.add_theme_font_size_override("font_size", 30)
	l.custom_minimum_size.x = 36
	row.add_child(l)
	return l


func _select_tool(t: Tool) -> void:
	current_tool = t
	for k in tool_buttons:
		var entry: Dictionary = tool_buttons[k]
		(entry["button"] as Button).set_pressed_no_signal(k == t)
		(entry["label"] as Label).add_theme_color_override("font_color", C_OUTLINE if k == t else C_PARCHMENT)
	match t:
		Tool.PAN: lbl_hint.text = "Drag to look around  ·  scroll to zoom  ·  WASD pans"
		Tool.ROAD: lbl_hint.text = "Click and drag to lay a sandy path  ·  right-drag pans"
		Tool.HUT: lbl_hint.text = "Build huts beside a path  ·  villagers move in over time"
		Tool.BULLDOZE: lbl_hint.text = "Drag to clear trees, paths and buildings"


func _update_stats() -> void:
	var huts := 0
	for c in occupants:
		if occupants[c]["type"] == "hut":
			huts += 1
	lbl_day.text = "Day %d" % (tick / TICKS_PER_DAY + 1)
	lbl_gold.text = str(int(gold))
	lbl_pop.text = str(population())
	lbl_huts.text = str(huts)


func _toast(text: String) -> void:
	lbl_toast.text = text
	toast_time = 2.0
	lbl_toast.modulate.a = 1.0
