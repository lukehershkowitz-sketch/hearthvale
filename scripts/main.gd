extends Node2D
## Hearthvale: a cozy isometric village builder.
## Milestone 1: map, camera, paths, huts. Style pass: block terrain, vegetation, props.
## Milestone 2: walking villagers with road pathfinding, jobs, and the food chain
## (wheat farm -> windmill -> bakery, fisher's hut), wells, storehouse and hut needs.
## Milestone 3: materials (woodcutter -> sawmill, quarry), house upgrades
## (hut -> cottage -> townhouse), the market, population unlocks and decorations.
## Milestone 4: a day/night cycle with lit windows, torches and fireflies, villagers who
## go home at night, shimmering water, and generated music, ambience and sound effects.

const TILE_SIZE := Vector2i(64, 32)
const MAP_SIZE := Vector2i(48, 48)
const SPRITE_OFFSET := Vector2(-32, -64) # 64x80 vegetation: ground point at (32, 64)
const BLD_OFFSET := Vector2(-32, -80) # 64x96 buildings: ground point at (32, 80)
const PROP_OFFSET := Vector2(-16, -34) # 32x40 props: ground point at (16, 34)
const VILLAGER_OFFSET := Vector2(-8, -15) # 16x16 villagers: feet at (8, 15)
const NONE := Vector2i(-1, -1)

enum Tile { GRASS, GRASS_FLOWERS, GRASS_TUFT, GRASS_CLOVER, PATH, WATER, COBBLE, FIELD_SOWN, FIELD_GROWING, FIELD_RIPE }
enum Tool { PAN, ROAD, HUT, FARM, MILL, BAKERY, FISHER, WELL, STORE, BULLDOZE, WOODCUT, SAWMILL, QUARRY, MARKET, DECOR }
enum Veg { OAK, AUTUMN, CYPRESS, PINE, BUSH, BIRCH, ROCKS, STUMP, PUMPKINS }
enum Prop { CRATE, BARREL, SACKS, HAY, LOGS, TORCH, BANNER, SIGNPOST, BENCH, BUCKET, POTS, CAMPFIRE, ROCKS, LANTERN, FLOWERS, FENCE }

const BASIC_TOOLS := [Tool.PAN, Tool.ROAD, Tool.BULLDOZE]
const CATS := [
	{"name": "Homes", "icon": ["ui", 3], "tools": [Tool.HUT, Tool.WELL, Tool.DECOR]},
	{"name": "Food", "icon": ["goods", 0], "tools": [Tool.FARM, Tool.MILL, Tool.BAKERY, Tool.FISHER]},
	{"name": "Materials", "icon": ["goods", 11], "tools": [Tool.WOODCUT, Tool.SAWMILL, Tool.QUARRY]},
	{"name": "Town", "icon": ["goods", 17], "tools": [Tool.STORE, Tool.MARKET]},
]
const SUB_KEYS := ["Q", "W", "E", "R"]
const TOOL_INFO := {
	Tool.PAN: {"name": "Look", "cost": 0, "key": "1", "icon": ["ui", 4], "hint": "Click a building to inspect it  ·  drag to look around  ·  Space pauses"},
	Tool.ROAD: {"name": "Path", "cost": 2, "key": "2", "icon": ["ui", 5], "hint": "Click and drag to lay a path  ·  villagers only walk on paths"},
	Tool.HUT: {"name": "Hut", "cost": 25, "key": "3", "icon": ["ui", 3], "bld": "hut", "hint": "Homes grow when fed and near a well, then upgrade to cottages and townhouses"},
	Tool.FARM: {"name": "Farm", "cost": 40, "key": "4", "icon": ["goods", 5], "bld": "farm", "hint": "Plants wheat fields on the grass around it  ·  2 farmers"},
	Tool.MILL: {"name": "Mill", "cost": 50, "key": "5", "icon": ["goods", 6], "bld": "mill", "hint": "Grinds wheat into flour  ·  1 miller", "unlock": 10},
	Tool.BAKERY: {"name": "Bakery", "cost": 60, "key": "6", "icon": ["goods", 7], "bld": "bakery", "hint": "Bakes flour into bread  ·  homes need bread to become cottages", "unlock": 10},
	Tool.FISHER: {"name": "Fisher", "cost": 30, "key": "7", "icon": ["goods", 8], "bld": "fisher", "hint": "Catches fish  ·  build it beside water"},
	Tool.WELL: {"name": "Well", "cost": 20, "key": "8", "icon": ["goods", 9], "bld": "well", "hint": "Water for every hut within 6 tiles"},
	Tool.STORE: {"name": "Store", "cost": 40, "key": "9", "icon": ["goods", 10], "bld": "store", "hint": "Workers bring goods here  ·  homes fetch food from it"},
	Tool.BULLDOZE: {"name": "Clear", "cost": 0, "key": "3", "icon": ["ui", 6], "hint": "Drag to clear trees, paths, fields and buildings"},
	Tool.WOODCUT: {"name": "Wood", "cost": 30, "icon": ["goods", 14], "bld": "woodcutter", "hint": "Chops trees within 4 tiles into logs, and replants  ·  build by a forest"},
	Tool.SAWMILL: {"name": "Sawmill", "cost": 50, "icon": ["goods", 15], "bld": "sawmill", "hint": "Saws logs into planks  ·  cottages need planks", "unlock": 10},
	Tool.QUARRY: {"name": "Quarry", "cost": 60, "icon": ["goods", 16], "bld": "quarry", "hint": "Cuts stone  ·  townhouses need stone", "unlock": 20},
	Tool.MARKET: {"name": "Market", "cost": 80, "icon": ["goods", 17], "bld": "market", "hint": "Homes within 8 tiles shop here and pay more  ·  townhouses need one", "unlock": 20},
	Tool.DECOR: {"name": "Decor", "cost": 5, "icon": ["goods", 18], "decor": true, "hint": "", "unlock": 15},
}
const BLD := {
	"hut": {"title": "Hut", "slot": -1, "workers": 0, "cost": 25},
	"farm": {"title": "Wheat Farm", "slot": 5, "workers": 2, "out": "wheat", "outfit": 1, "cost": 40},
	"mill": {"title": "Windmill", "slot": 1, "workers": 1, "inp": "wheat", "out": "flour", "out_n": 1, "work": 3, "outfit": 2, "cost": 50},
	"bakery": {"title": "Bakery", "slot": 2, "workers": 2, "inp": "flour", "out": "bread", "out_n": 3, "work": 6, "outfit": 2, "cost": 60},
	"fisher": {"title": "Fisher's Hut", "slot": 3, "workers": 1, "out": "fish", "out_n": 1, "work": 6, "outfit": 3, "cost": 30},
	"well": {"title": "Well", "slot": 4, "workers": 0, "cost": 20},
	"store": {"title": "Storehouse", "slot": 0, "workers": 0, "cost": 40},
	"woodcutter": {"title": "Woodcutter", "sheet": "m3", "slot": 0, "workers": 1, "out": "logs", "out_n": 2, "work": 8, "outfit": 4, "cost": 30},
	"sawmill": {"title": "Sawmill", "sheet": "m3", "slot": 1, "workers": 1, "inp": "logs", "out": "planks", "out_n": 1, "work": 5, "outfit": 4, "cost": 50},
	"quarry": {"title": "Quarry", "sheet": "m3", "slot": 2, "workers": 2, "out": "stone", "out_n": 1, "work": 8, "outfit": 5, "cost": 60},
	"market": {"title": "Market", "sheet": "m3", "slot": 3, "workers": 0, "cost": 80},
}
const GOOD_ICON := {"wheat": 0, "flour": 1, "bread": 2, "fish": 3, "water": 4, "logs": 11, "planks": 12, "stone": 13}
const STOCK_ORDER := ["wheat", "flour", "bread", "fish", "logs", "planks", "stone"]
const HOUSE_CAP := [4, 6, 8]
const HOUSE_TITLE := ["Hut", "Cottage", "Townhouse"]
const MARKET_RANGE := 8.0
const UPGRADE_TICKS := 8
const BREAD_FRESH := 48 # ticks a bread delivery keeps a home happy
const TREE_RANGE := 4
const REGROW_TICKS := 70
const CHOPPABLE := [Veg.OAK, Veg.AUTUMN, Veg.CYPRESS, Veg.PINE, Veg.BIRCH]
const DECOR_CHOICES := [Prop.BENCH, Prop.LANTERN, Prop.FLOWERS, Prop.FENCE, Prop.BARREL, Prop.CRATE, Prop.HAY, Prop.BANNER, Prop.TORCH, Prop.POTS]
const FOODS := ["bread", "fish"]
const TICK_SECONDS := 1.0
const TICKS_PER_DAY := 24 # economy day: food and bread timings
const DAY_LENGTH := 240 # ticks in one visible day and night (4 minutes at 1x)
## Window glass (2b2c44, 4f5f86) is dark by day; it and these lamp and fire colours light up at night.
const WINDOW_COLOURS := [Color("d39b3a"), Color("f3d27a"), Color("f6a23a"), Color("ffe08a"), Color("e0612a"), Color("2b2c44"), Color("4f5f86")]
## Chimney tops from the ground point: huts by variant, then houses by sheet slot.
const HUT_SMOKE := [Vector2(-3, -43), Vector2(10, -35), Vector2(-3, -43), Vector2(10, -36)]
const HOUSE_SMOKE := [Vector2(13, -39), Vector2(-3, -49), Vector2(-2, -60), Vector2(-1, -61)]
const WALK_SPEED := 26.0 # px per second at 1x
const WELL_RANGE := 6.0
const OUTPUT_CAP := 6
const FIELD_GROW := 8.0 # growth points per stage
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
const C_GOOD := Color("b2d66a")
const C_BAD := Color("eaa173")

var tex_terrain: Texture2D = preload("res://assets/art/terrain_blocks.png")
var tex_veg: Texture2D = preload("res://assets/art/vegetation.png")
var tex_nature_b: Texture2D = preload("res://assets/art/nature_b.png")
var tex_huts: Texture2D = preload("res://assets/art/huts_v2.png")
var tex_bld: Texture2D = preload("res://assets/art/buildings_m2.png")
var tex_bld3: Texture2D = preload("res://assets/art/buildings_m3.png")
var tex_houses: Texture2D = preload("res://assets/art/houses_m3.png")
var tex_sails: Texture2D = preload("res://assets/art/mill_sails.png")
var tex_villagers: Texture2D = preload("res://assets/art/villagers.png")
var tex_goods: Texture2D = preload("res://assets/art/goods_icons.png")
var tex_props: Texture2D = preload("res://assets/art/props_v2.png")
var tex_icons: Texture2D = preload("res://assets/art/ui_icons.png")
var tex_frame: Texture2D = preload("res://assets/art/ui_frame.png") # 2x: oak panel, then button normal, hover, pressed
var snd := {
	"music": preload("res://assets/audio/music.ogg"), "day": preload("res://assets/audio/ambience_day.ogg"),
	"night": preload("res://assets/audio/ambience_night.ogg"), "place": preload("res://assets/audio/place.ogg"),
	"road": preload("res://assets/audio/road.ogg"), "demolish": preload("res://assets/audio/demolish.ogg"),
	"coin": preload("res://assets/audio/coin.ogg"), "unlock": preload("res://assets/audio/unlock.ogg"),
	"upgrade": preload("res://assets/audio/upgrade.ogg"), "click": preload("res://assets/audio/click.ogg"),
}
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
var add_material: CanvasItemMaterial
var tex_glow: Texture2D
var emit_tex := {} # sheet texture -> its lit-window texture
var grade: CanvasModulate
var day_gradient: Gradient
var fireflies: CPUParticles2D
var glows: Array = [] # {node, kind, phase, owner}
var day_time := 0.3
var day_num := 1
var darkness := 0.0
var music_player: AudioStreamPlayer
var amb_day: AudioStreamPlayer
var amb_night: AudioStreamPlayer
var sfx_players: Array = []
var muted := false
var day_icon: TextureRect
var mute_button: Button
var astar := AStarGrid2D.new()
var timer: Timer

var terrain := {} # Vector2i -> Tile
var occupants := {} # Vector2i -> Dictionary (type, node, and per-building state)
var field_growth := {} # field cell -> growth points
var field_owner := {} # field cell -> farm cell
var villagers: Array = [] # Array of Dictionary
var stock := {"wheat": 0, "flour": 0, "bread": 10, "fish": 0, "logs": 0, "planks": 0, "stone": 0}
var regrow := {} # stump cell -> ticks until a tree grows back
var unlocked := {} # Tool -> true
var decor_index := 0
var current_cat := -1
var entry_cell := NONE # where newcomers walk in

var gold := 200.0
var tick := 0
var speed := 1
var anim_time := 0.0
var current_tool: Tool = Tool.ROAD
var zoom_index := 1
var dragging_cam := false
var press_pos := Vector2.ZERO
var painting := false
var last_painted := Vector2i(-999, -999)
var rng := RandomNumberGenerator.new()
var store_warned := false

# UI
var lbl_day: Label
var lbl_gold: Label
var lbl_pop: Label
var stock_labels := {}
var lbl_toast: Label
var lbl_hint: Label
var tool_buttons := {}
var cat_buttons := {}
var sub_rows := {}
var sub_panel: PanelContainer
var speed_buttons := {}
var info_panel: PanelContainer
var info_title: Label
var info_body: Label
var info_cell := NONE
var toast_time := 0.0


func _ready() -> void:
	rng.seed = 20261220
	for f in [font_regular, font_title]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	for t in TOOL_INFO:
		if not TOOL_INFO[t].has("unlock"):
			unlocked[t] = true
	_make_textures()
	_build_world()
	_build_ui()
	# Pick up where the village was left: a save chosen in the ledger, else the autosave.
	var data: Dictionary = pending_load
	if data.is_empty() and not start_fresh:
		data = _read_save(0)
	pending_load = {}
	start_fresh = false
	var loaded := false
	if not data.is_empty():
		_apply_snapshot(data)
		loaded = true
		entry_cell = MAP_SIZE / 2 + Vector2i(-4, 0)
	else:
		_generate_map()
	timer = Timer.new()
	timer.wait_time = TICK_SECONDS
	timer.autostart = true
	timer.timeout.connect(_on_tick)
	add_child(timer)
	_setup_audio()
	_select_tool(Tool.ROAD)
	_set_speed(1)
	_update_stats()
	_refresh_buttons()
	if loaded:
		_toast("Welcome back to day %d" % day_num)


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

	add_material = CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	# A stepped, dithered round glow: reads as pixel light rather than a smooth blur.
	var g := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0 + (0.04 if (x + y) % 2 == 0 else -0.04)
			var v := 0.0
			if d < 0.25: v = 0.55
			elif d < 0.5: v = 0.32
			elif d < 0.75: v = 0.16
			elif d < 1.0: v = 0.06
			g.set_pixel(x, y, Color(v, v, v, 1.0))
	tex_glow = ImageTexture.create_from_image(g)
	for t in [tex_huts, tex_bld, tex_bld3, tex_houses]:
		emit_tex[t] = _emission_of(t)


## A texture with only the window and fire pixels of a sheet, for night glow.
func _emission_of(t: Texture2D) -> Texture2D:
	var src := t.get_image()
	if src.is_compressed():
		src.decompress()
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a < 0.5:
				continue
			for w in WINDOW_COLOURS:
				if absf(c.r - w.r) + absf(c.g - w.g) + absf(c.b - w.b) < 0.03:
					out.set_pixel(x, y, Color(1.0, 0.86, 0.55, 1.0))
					break
	return ImageTexture.create_from_image(out)


# ---------------------------------------------------------------- world setup

func _build_world() -> void:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE
	var src := TileSetAtlasSource.new()
	src.texture = tex_terrain
	src.texture_region_size = Vector2i(64, 48)
	# Row 0: one block per Tile. Rows 1 and 2: path and water pieces, one per
	# neighbour mask (see _ground_mask), so edges fade into the grass.
	for row in 3:
		for i in (Tile.size() if row == 0 else 16):
			src.create_tile(Vector2i(i, row))
			# Blocks are 48px tall: the top diamond is the upper 32px, a low earth lip below.
			src.get_tile_data(Vector2i(i, row), 0).texture_origin = Vector2i(0, -8)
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
	ghost.region_enabled = true
	ghost.centered = false
	ghost.z_index = 10
	add_child(ghost)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	cam.zoom = Vector2.ONE * ZOOM_LEVELS[zoom_index]
	cam.position = ground.map_to_local(MAP_SIZE / 2)

	# The light of the day over the world (UI is on its own layer).
	grade = CanvasModulate.new()
	add_child(grade)
	day_gradient = Gradient.new()
	day_gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.25, 0.32, 0.5, 0.7, 0.78, 0.86, 0.9, 1.0])
	day_gradient.colors = PackedColorArray([
		Color(0.3, 0.34, 0.6), Color(0.32, 0.36, 0.62), Color(0.86, 0.62, 0.62), Color(1.0, 0.93, 0.85),
		Color(1.0, 0.98, 0.92), Color(1.0, 0.95, 0.85), Color(1.0, 0.72, 0.5), Color(0.55, 0.45, 0.66),
		Color(0.32, 0.36, 0.62), Color(0.3, 0.34, 0.6)])

	# Water twinkles: a few pixels of the lake surface catch the light.
	var ws := Shader.new()
	ws.code = """
shader_type canvas_item;
varying vec2 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(12.9898, 78.233))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void fragment() {
	vec4 c = COLOR;
	// Broad patches of shade and sun across the meadow, in world space so they
	// run across tiles: only the main grass colour changes, a palette step at a time.
	if (distance(c.rgb, vec3(0.420, 0.502, 0.282)) < 0.02) {
		vec2 px = floor(wpos);
		vec2 q = vec2(px.x * 0.5, px.y) / 46.0;
		float n = vnoise(q) * 0.7 + vnoise(q * 2.7 + 5.0) * 0.3;
		bool dither = mod(floor(px.x / 2.0) + px.y, 2.0) == 0.0;
		if (n < 0.24 || (n < 0.27 && dither)) c.rgb = vec3(0.282, 0.373, 0.243);
		else if (n > 0.84 || (n > 0.81 && dither)) c.rgb = vec3(0.584, 0.639, 0.357); // sunny patches stay small so paths read first
	}
	if (distance(c.rgb, vec3(0.247, 0.455, 0.678)) < 0.04) {
		vec2 cell = floor(wpos / 2.0);
		float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float tw = sin(TIME * 1.6 + n * 40.0);
		if (n > 0.975 && tw > 0.5) c.rgb = vec3(0.66, 0.85, 0.92);
		else if (n > 0.94 && tw > 0.75) c.rgb = vec3(0.39, 0.64, 0.81);
	}
	COLOR = c;
}
"""
	var wm := ShaderMaterial.new()
	wm.shader = ws
	ground.material = wm

	# Fireflies drift over the valley at night.
	fireflies = CPUParticles2D.new()
	fireflies.texture = tex_pixel
	fireflies.material = add_material
	fireflies.amount = 60
	fireflies.lifetime = 6.0
	fireflies.preprocess = 6.0
	fireflies.local_coords = false
	fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fireflies.emission_rect_extents = Vector2(700, 400)
	fireflies.direction = Vector2(1, 0)
	fireflies.spread = 180.0
	fireflies.gravity = Vector2.ZERO
	fireflies.initial_velocity_min = 2.0
	fireflies.initial_velocity_max = 7.0
	fireflies.scale_amount_min = 0.5
	fireflies.scale_amount_max = 0.5
	var fg := Gradient.new()
	fg.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.7, 1.0])
	fg.colors = PackedColorArray([Color(0, 0, 0), Color(0.9, 1.0, 0.4), Color(0.2, 0.25, 0.1), Color(0.9, 1.0, 0.4), Color(0, 0, 0)])
	fireflies.color_ramp = fg
	fireflies.z_index = 30
	add_child(fireflies)

	# Villagers walk on paths only: every cell starts solid, paths open up.
	astar.region = Rect2i(Vector2i.ZERO, MAP_SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	astar.fill_solid_region(astar.region, true)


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

	# A starter path through the middle of the clearing, a little camp and a storehouse.
	for i in range(-4, 5):
		_set_terrain(centre + Vector2i(i, 0), Tile.PATH)
	entry_cell = centre + Vector2i(-4, 0)
	_place_prop(centre + Vector2i(-5, 1), Prop.SIGNPOST, Vector2(0.4, -0.2))
	_place_prop(centre + Vector2i(1, 2), Prop.CAMPFIRE, Vector2.ZERO)
	_place_prop(centre + Vector2i(2, 2), Prop.LOGS, Vector2(-0.5, 0))
	_place_prop(centre + Vector2i(1, -1), Prop.BANNER, Vector2(0, 0.4))
	_place_prop(centre + Vector2i(4, -1), Prop.TORCH, Vector2(0, 0.5))
	_place_prop(centre + Vector2i(-3, -1), Prop.TORCH, Vector2(0, 0.5))
	_add_building(centre + Vector2i(-1, -1), "store", false)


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
	_refresh_ground(c)
	for n in GROUND_SIDES:
		_refresh_ground(c + n)
	if _in_map(c):
		astar.set_point_solid(c, t != Tile.PATH)


## Neighbours in mask-bit order: NE, SE, SW, NW (bits 1, 2, 4, 8).
const GROUND_SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## Which sides of c join a tile of the same kind. Off the map counts as joined,
## so lakes and paths run cleanly off the edge.
func _ground_mask(c: Vector2i, t: int) -> int:
	var m := 0
	for i in 4:
		var n: Vector2i = c + GROUND_SIDES[i]
		if not _in_map(n) or terrain.get(n, -1) == t:
			m |= 1 << i
	return m


func _refresh_ground(c: Vector2i) -> void:
	if not terrain.has(c):
		return
	var t: int = terrain[c]
	if t == Tile.PATH:
		ground.set_cell(c, 0, Vector2i(_ground_mask(c, t), 1))
	elif t == Tile.WATER:
		ground.set_cell(c, 0, Vector2i(_ground_mask(c, t), 2))
	elif t == Tile.GRASS:
		# Plain grass shows a mix of the quiet variants, picked by place, so the
		# ground has no grid. Only the look changes: the cell stays GRASS.
		var r := absi(hash(c)) % 100
		var look := Tile.GRASS if r < 55 else (Tile.GRASS_TUFT if r < 80 else Tile.GRASS_CLOVER)
		ground.set_cell(c, 0, Vector2i(look, 0))
	else:
		ground.set_cell(c, 0, Vector2i(t, 0))


func _in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < MAP_SIZE.x and c.y < MAP_SIZE.y


func _is_grass(c: Vector2i) -> bool:
	return terrain.get(c, -1) in [Tile.GRASS, Tile.GRASS_FLOWERS, Tile.GRASS_TUFT, Tile.GRASS_CLOVER]


func _is_field(c: Vector2i) -> bool:
	return terrain.get(c, -1) in [Tile.FIELD_SOWN, Tile.FIELD_GROWING, Tile.FIELD_RIPE]


func _is_building(c: Vector2i) -> bool:
	return occupants.has(c) and BLD.has(occupants[c]["type"])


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


func _place_tree(c: Vector2i, kind: Veg, saved := {}) -> void:
	var nudge := Vector2(rng.randi_range(-5, 5), rng.randi_range(-2, 3))
	if saved.has("n"):
		nudge = Vector2(saved["n"][0], saved["n"][1])
	var tex := tex_veg if kind < Veg.BIRCH else tex_nature_b
	var slot := kind if kind < Veg.BIRCH else kind - Veg.BIRCH
	var shadow := 0.75
	if kind in [Veg.BUSH, Veg.STUMP, Veg.PUMPKINS]: shadow = 0.5
	elif kind == Veg.ROCKS: shadow = 0.8
	var s := _make_sprite(tex, Rect2(slot * 64, 0, 64, 80), SPRITE_OFFSET, c, nudge, shadow)
	s.flip_h = rng.randf() < 0.0 # one light for everything: never mirror
	if saved.has("f"):
		s.flip_h = bool(saved["f"])
	if kind not in STILL_VEG:
		s.material = sway_material.duplicate()
		(s.material as ShaderMaterial).set_shader_parameter("phase", rng.randf() * TAU)
		(s.material as ShaderMaterial).set_shader_parameter("strength", 0.6 if kind == Veg.BUSH else 1.2)
	occupants[c] = {"type": "tree", "node": s, "kind": kind, "nudge": nudge, "flip": s.flip_h}


func _place_prop(c: Vector2i, kind: Prop, toward: Vector2, saved := {}) -> void:
	var nudge := (toward * 10.0 + Vector2(rng.randi_range(-3, 3), rng.randi_range(-2, 2))).round()
	if saved.has("n"):
		nudge = Vector2(saved["n"][0], saved["n"][1])
	var s := _make_sprite(tex_props, Rect2(kind * 32, 0, 32, 40), PROP_OFFSET, c, nudge, 0.35)
	occupants[c] = {"type": "decor", "node": s, "kind": kind, "nudge": nudge}
	if kind in [Prop.TORCH, Prop.CAMPFIRE]:
		_add_embers(s, Vector2(-1, -25) if kind == Prop.TORCH else Vector2(1, -16), 4 if kind == Prop.TORCH else 8)
	if kind in [Prop.TORCH, Prop.CAMPFIRE, Prop.LANTERN]:
		var flame := Vector2(-1, -22) if kind == Prop.TORCH else (Vector2(1, -13) if kind == Prop.CAMPFIRE else Vector2(3, -13))
		_add_glow(s, flame, 0.7 if kind == Prop.CAMPFIRE else 0.5, "flame")
		_add_glow(s, Vector2(0, 0), 2.2 if kind == Prop.CAMPFIRE else 1.6, "pool")
	if saved.is_empty():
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


func _make_smoke(parent: Node2D, at: Vector2) -> CPUParticles2D:
	var smoke := CPUParticles2D.new()
	smoke.texture = tex_pixel
	smoke.position = at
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
	parent.add_child(smoke)
	return smoke


func _clear_occupant(c: Vector2i) -> void:
	if not occupants.has(c):
		return
	var o: Dictionary = occupants[c]
	if BLD.has(o["type"]):
		_remove_building(c)
	else:
		o["node"].queue_free()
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
					if mb.pressed:
						press_pos = mb.position
					elif mb.position.distance_to(press_pos) < 6.0:
						_inspect(_mouse_cell())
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
		var key := (event as InputEventKey).physical_keycode
		if menu_panel_open():
			if key == KEY_ESCAPE:
				_toggle_menu()
			return
		if key == KEY_ESCAPE:
			if current_tool == Tool.PAN and info_cell == NONE:
				_toggle_menu()
			else:
				_select_tool(Tool.PAN)
				_inspect(NONE)
		elif key == KEY_M:
			_toggle_mute()
		elif key == KEY_SPACE:
			_set_speed(0 if speed > 0 else 1)
		elif key >= KEY_1 and key <= KEY_3:
			_select_tool(BASIC_TOOLS[key - KEY_1])
		elif key >= KEY_4 and key <= KEY_7:
			_open_cat(key - KEY_4)
		elif key in [KEY_Q, KEY_W, KEY_E, KEY_R] and current_cat >= 0:
			var tools: Array = CATS[current_cat]["tools"]
			var idx: int = [KEY_Q, KEY_W, KEY_E, KEY_R].find(key)
			if idx < tools.size():
				_select_tool(tools[idx])
		elif key == KEY_T and current_tool == Tool.DECOR:
			_select_tool(Tool.DECOR)
		elif key in [KEY_EQUAL, KEY_KP_ADD]:
			_zoom(1)
		elif key in [KEY_MINUS, KEY_KP_SUBTRACT]:
			_zoom(-1)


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
	var dt := delta * speed
	anim_time += dt
	_advance_clock(dt)
	_move_villagers(dt)
	_animate_buildings()
	_update_glows()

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
	var bld: String = TOOL_INFO[current_tool].get("bld", "")
	cursor.visible = visible_cell
	ghost.visible = visible_cell and (bld != "" or current_tool == Tool.DECOR)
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
	var info: Dictionary = TOOL_INFO[current_tool]
	var built := _is_building(c)
	if not unlocked.has(current_tool):
		return "Unlocks at %d villagers" % info["unlock"]
	match current_tool:
		Tool.PAN:
			return ""
		Tool.DECOR:
			if occupants.has(c): return "Something is here"
			if not _is_grass(c): return "Decorations go on grass"
		Tool.ROAD:
			if terrain.get(c) == Tile.PATH: return "Already a path"
			if terrain.get(c) == Tile.WATER: return "Can't build on water"
			if _is_field(c): return "A wheat field is here"
			if built: return "Something is built here"
		Tool.BULLDOZE:
			if not occupants.has(c) and terrain.get(c) != Tile.PATH and not _is_field(c): return "Nothing to clear"
		_:
			var kind: String = info["bld"]
			if built: return "Something is built here"
			if _is_field(c): return "A wheat field is here"
			if not _is_grass(c): return "Buildings need grassy ground"
			if kind != "well" and not _next_to_road(c): return "%s needs a path beside it" % BLD[kind]["title"]
			if kind == "fisher" and not _near_water(c): return "Fishers need water beside them"
			if kind == "woodcutter" and _find_tree(c) == NONE: return "Woodcutters need trees within 4 tiles"
	if gold < info["cost"]:
		return "Not enough gold"
	return ""


func _apply_tool(c: Vector2i) -> void:
	if c == last_painted:
		return
	last_painted = c
	var why := _can_apply(c)
	if why != "":
		# Only nag on single clicks; dragging over invalid cells is normal.
		if not (painting and current_tool in [Tool.ROAD, Tool.BULLDOZE] and why in ["Already a path", "Nothing to clear", "A wheat field is here", "Something is built here"]):
			_toast(why)
		return
	var info: Dictionary = TOOL_INFO[current_tool]
	gold -= info["cost"]
	match current_tool:
		Tool.ROAD:
			_clear_occupant(c)
			_set_terrain(c, Tile.PATH)
			_dust(ground.map_to_local(c), Color("c2a27a"))
			_sfx("road", -8.0)
		Tool.BULLDOZE:
			if occupants.has(c):
				if _is_building(c):
					gold += int(BLD[occupants[c]["type"]]["cost"] * 0.4)
				_clear_occupant(c)
			elif _is_field(c):
				_remove_field(c)
			elif terrain.get(c) == Tile.PATH:
				gold += 1
				_set_terrain(c, Tile.GRASS)
				_reroute_after_road_change()
			_dust(ground.map_to_local(c), Color("94683f"))
			_sfx("demolish", -6.0)
		Tool.DECOR:
			_place_prop(c, DECOR_CHOICES[decor_index], Vector2.ZERO)
			_sfx("place", -6.0)
		_:
			_clear_occupant(c)
			_add_building(c, info["bld"], true)
			_sfx("place")
	_update_stats()


func _add_building(c: Vector2i, kind: String, with_fx: bool, variant := -1) -> Dictionary:
	var d: Dictionary = BLD[kind]
	var s: Sprite2D
	var o := {"type": kind, "residents": 0, "workers": [], "input": 0, "output": 0, "progress": 0.0, "fields": [], "food": 0.0, "active": false,
		"level": 1, "variant": rng.randi() % 4, "bread_t": 999, "ready": 0}
	if variant >= 0:
		o["variant"] = variant
	if kind == "hut":
		s = _make_sprite(tex_huts, Rect2(int(o["variant"]) * 64, 0, 64, 96), BLD_OFFSET, c, Vector2.ZERO, 1.05)
		o["smoke"] = _make_smoke(s, HUT_SMOKE[int(o["variant"])])
	else:
		s = _make_sprite(_bld_tex(kind), Rect2(int(d["slot"]) * 64, 0, 64, 96), BLD_OFFSET, c, Vector2.ZERO, 1.1)
	o["node"] = s
	occupants[c] = o
	var win := Sprite2D.new()
	win.texture = emit_tex[s.texture]
	win.region_enabled = true
	win.region_rect = s.region_rect
	win.centered = false
	win.offset = s.offset
	win.material = add_material
	win.modulate = Color(0, 0, 0)
	s.add_child(win)
	o["win"] = win
	glows.append({"node": win, "kind": "window", "phase": rng.randf() * TAU, "owner": o})
	match kind:
		"mill":
			var sails := Sprite2D.new()
			sails.texture = tex_sails
			sails.region_enabled = true
			sails.region_rect = Rect2(0, 0, 64, 64)
			sails.position = Vector2(-9, -40)
			s.add_child(sails)
			o["sails"] = sails
			o["sail_t"] = 0.0
		"bakery":
			o["smoke"] = _make_smoke(s, Vector2(8, -35))
		"woodcutter":
			o["smoke"] = _make_smoke(s, Vector2(-1, -35))
		"farm":
			# A loaded farm (variant given) gets its saved fields back instead.
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n := c + Vector2i(dx, dy)
					if variant >= 0 or n == c or not _in_map(n) or not _is_grass(n) or occupants.has(n):
						continue
					_set_terrain(n, Tile.FIELD_SOWN)
					field_growth[n] = rng.randf() * 4.0
					field_owner[n] = c
					o["fields"].append(n)
			if with_fx and o["fields"].is_empty():
				_toast("No free grass around the farm for fields")
	if with_fx:
		_pop(s)
		_dust(ground.map_to_local(c), Color("c2a27a"))
		if kind == "hut":
			_decorate_around(c)
		if kind in ["mill", "bakery"] and not _has_store():
			_toast("Workers need a storehouse to bring goods to")
	return o


func _bld_tex(kind: String) -> Texture2D:
	return tex_bld3 if BLD[kind].get("sheet", "") == "m3" else tex_bld


func _find_tree(c: Vector2i) -> Vector2i:
	var best := NONE
	var best_d := 999.0
	for dy in range(-TREE_RANGE, TREE_RANGE + 1):
		for dx in range(-TREE_RANGE, TREE_RANGE + 1):
			var n := c + Vector2i(dx, dy)
			if occupants.has(n) and occupants[n]["type"] == "tree" and occupants[n].get("kind", -1) in CHOPPABLE:
				var dd := Vector2(dx, dy).length()
				if dd < best_d:
					best_d = dd
					best = n
	return best


func _chop(n: Vector2i) -> void:
	_dust(ground.map_to_local(n) + Vector2(0, -16), Color("4f8a4b"), 16)
	_clear_occupant(n)
	_place_tree(n, Veg.STUMP)
	regrow[n] = REGROW_TICKS + rng.randi_range(0, 30)


func _regrow_tick() -> void:
	for n in regrow.keys():
		var o: Dictionary = occupants.get(n, {})
		if o.is_empty() or o["type"] != "tree" or o.get("kind", -1) != Veg.STUMP:
			regrow.erase(n)
			continue
		regrow[n] -= 1
		if regrow[n] <= 0:
			regrow.erase(n)
			_clear_occupant(n)
			_place_tree(n, [Veg.OAK, Veg.PINE, Veg.BIRCH, Veg.OAK][rng.randi() % 4])
			_pop(occupants[n]["node"])


func _upgrade_house(c: Vector2i, o: Dictionary) -> void:
	o["level"] += 1
	_set_house_look(o)
	var s: Sprite2D = o["node"]
	_sfx("upgrade", -4.0)
	_pop(s)
	_dust(ground.map_to_local(c), Color("d2c4a8"), 24)
	_float_text(ground.map_to_local(c) + Vector2(0, -90), HOUSE_TITLE[o["level"] - 1] + "!")
	_toast("A home grew into a %s" % HOUSE_TITLE[o["level"] - 1].to_lower())


## Shows a cottage or townhouse for a home of level 2 or 3.
func _set_house_look(o: Dictionary) -> void:
	var s: Sprite2D = o["node"]
	var slot := int(o["variant"]) % 2 + (0 if o["level"] == 2 else 2)
	s.texture = tex_houses
	s.region_rect = Rect2(slot * 64, 0, 64, 96)
	s.offset = BLD_OFFSET
	var win: Sprite2D = o["win"]
	win.texture = emit_tex[tex_houses]
	win.region_rect = s.region_rect
	win.offset = s.offset
	(o["smoke"] as CPUParticles2D).position = HOUSE_SMOKE[slot]


func _market_near(c: Vector2i) -> bool:
	for m in occupants:
		if occupants[m]["type"] == "market" and Vector2(m).distance_to(Vector2(c)) <= MARKET_RANGE:
			return true
	return false


## What a home still needs for its next level; empty when it can upgrade.
func _upgrade_needs(c: Vector2i, o: Dictionary) -> Array:
	var needs: Array = []
	var lvl: int = o["level"]
	if lvl >= 3:
		return ["(top level)"]
	if o["residents"] < HOUSE_CAP[lvl - 1]: needs.append("a full house")
	if o["food"] <= 0.0: needs.append("food")
	if not _well_near(c): needs.append("a well")
	if o["bread_t"] >= BREAD_FRESH: needs.append("bread")
	if lvl == 1 and stock["planks"] < 4: needs.append("4 planks")
	if lvl == 2:
		if not _market_near(c): needs.append("a market nearby")
		if stock["stone"] < 4: needs.append("4 stone")
		if stock["planks"] < 2: needs.append("2 planks")
	return needs


func _decorate_around(c: Vector2i) -> void:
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


func _remove_building(c: Vector2i) -> void:
	var o: Dictionary = occupants[c]
	occupants.erase(c)
	o["node"].queue_free()
	for f in o["fields"]:
		field_growth.erase(f)
		field_owner.erase(f)
		_set_terrain(f, Tile.GRASS)
	# Residents leave the valley with their home; workers lose their job.
	for v in villagers.duplicate():
		if v["home"] == c:
			_drop_job(v)
			v["node"].queue_free()
			villagers.erase(v)
		elif v["job"] == c:
			_drop_job(v)
			if v["inside"] == c or v["dest"] == c:
				_send_home_now(v)
		elif v["dest"] == c:
			_send_home_now(v)
	if info_cell == c:
		_inspect(NONE)


func _remove_field(c: Vector2i) -> void:
	var farm: Vector2i = field_owner.get(c, NONE)
	if occupants.has(farm):
		occupants[farm]["fields"].erase(c)
	field_growth.erase(c)
	field_owner.erase(c)
	_set_terrain(c, Tile.GRASS)


func _next_to_road(c: Vector2i) -> bool:
	return _door(c) != NONE


func _door(c: Vector2i) -> Vector2i:
	for n in ground.get_surrounding_cells(c):
		if terrain.get(n) == Tile.PATH:
			return n
	return NONE


func _near_water(c: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if terrain.get(c + Vector2i(dx, dy)) == Tile.WATER:
				return true
	return false


func _pop(node: Node2D) -> void:
	node.scale = Vector2(1.25, 0.7)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(0.9, 1.12), 0.08)
	tw.tween_property(node, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _dust(at: Vector2, color: Color, amount := 14) -> void:
	var p := CPUParticles2D.new()
	p.texture = tex_pixel
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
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


# ---------------------------------------------------------------- pathfinding

## The cells to walk through to get from cell a to cell b (a building or a path cell),
## travelling on paths only. Empty when there is no way.
func _route(a: Vector2i, b: Vector2i) -> Array:
	var ra := a if terrain.get(a) == Tile.PATH else _door(a)
	var rb := b if terrain.get(b) == Tile.PATH else _door(b)
	if ra == NONE or rb == NONE:
		return []
	var cells: Array = []
	if ra == rb:
		cells.append(ra)
	else:
		var p := astar.get_id_path(ra, rb)
		if p.is_empty():
			return []
		for cell in p:
			cells.append(cell)
	if cells[0] == a:
		cells.pop_front()
	if terrain.get(b) != Tile.PATH:
		cells.append(b)
	if cells.is_empty():
		cells.append(b)
	return cells


func _reachable(a: Vector2i, b: Vector2i) -> bool:
	return not _route(a, b).is_empty()


func _nearest_store(from: Vector2i, shop := false) -> Vector2i:
	var best := NONE
	var best_len := 1 << 30
	for c in occupants:
		var t: String = occupants[c]["type"]
		if not (t == "store" or (shop and t == "market")):
			continue
		var r := _route(from, c)
		if not r.is_empty() and r.size() < best_len:
			best_len = r.size()
			best = c
	return best


func _has_store() -> bool:
	for c in occupants:
		if occupants[c]["type"] == "store":
			return true
	return false


func _reroute_after_road_change() -> void:
	# Anyone mid-walk whose way was cut finds a new way, or heads home.
	for v in villagers:
		if v["state"] != "walk" or v["path"].is_empty():
			continue
		var r := _route(v["at"], v["dest"])
		if r.is_empty():
			_send_home_now(v)
		else:
			v["path"] = r


# ---------------------------------------------------------------- villagers

func _spawn_villager(home: Vector2i) -> void:
	var v := _make_villager(home)
	# Newcomers walk in from the signpost if they can.
	if entry_cell != NONE and terrain.get(entry_cell) == Tile.PATH:
		v["at"] = entry_cell
		v["inside"] = NONE
		if not _walk(v, home, "arrive"):
			v["inside"] = home
			v["at"] = home


func _make_villager(home: Vector2i) -> Dictionary:
	var node := Node2D.new()
	var spr := Sprite2D.new()
	spr.texture = tex_villagers
	spr.region_enabled = true
	spr.region_rect = Rect2(0, 0, 16, 16)
	spr.centered = false
	spr.offset = VILLAGER_OFFSET
	node.add_child(spr)
	var sh := Sprite2D.new()
	sh.texture = tex_shadow
	sh.scale = Vector2(0.28, 0.28)
	sh.show_behind_parent = true
	spr.add_child(sh)
	var carry := Sprite2D.new()
	carry.texture = tex_goods
	carry.region_enabled = true
	carry.region_rect = Rect2(0, 16, 8, 8)
	carry.centered = false
	carry.position = Vector2(-2, -11)
	carry.visible = false
	node.add_child(carry)
	_add_glow(node, Vector2(0, -6), 0.55, "walker")
	objects.add_child(node)
	var v := {
		"node": node, "spr": spr, "carry_spr": carry,
		"home": home, "job": NONE, "outfit": 0,
		"state": "inside", "inside": home, "at": home, "dest": home, "path": [], "purpose": "",
		"carry": "", "carry_n": 0, "timer": rng.randi_range(2, 5), "shift": 0, "deliveries": 0,
		"jit": Vector2(rng.randi_range(-4, 4), rng.randi_range(-2, 2)), "phase": rng.randf() * 4.0, "back": false,
		# 0 SE, 1 SW, 2 NE, 3 NW; look picks one of three skin and hair rows per outfit.
		"facing": 0, "look": (home.x * 7 + home.y * 3 + villagers.size()) % 3,
	}
	villagers.append(v)
	node.position = ground.map_to_local(home)
	node.visible = false
	return v


## Start walking from where v is to cell dest. Returns false if there is no way.
func _walk(v: Dictionary, dest: Vector2i, purpose: String) -> bool:
	var r := _route(v["at"], dest)
	if r.is_empty():
		return false
	v["path"] = r
	v["dest"] = dest
	v["purpose"] = purpose
	v["state"] = "walk"
	v["inside"] = NONE
	v["node"].position = ground.map_to_local(v["at"]) + (v["jit"] if terrain.get(v["at"]) == Tile.PATH else Vector2.ZERO)
	v["node"].visible = true
	return true


func _send_home_now(v: Dictionary) -> void:
	v["state"] = "inside"
	v["inside"] = v["home"]
	v["at"] = v["home"]
	v["dest"] = v["home"]
	v["path"] = []
	v["timer"] = 3
	_set_carry(v, "", 0)
	v["node"].visible = false
	v["node"].position = ground.map_to_local(v["home"])


func _drop_job(v: Dictionary) -> void:
	var j: Vector2i = v["job"]
	if occupants.has(j):
		occupants[j]["workers"].erase(v)
	v["job"] = NONE
	_set_outfit(v, 0)


func _set_outfit(v: Dictionary, outfit: int) -> void:
	v["outfit"] = outfit


## Goods are held at the chest walking towards the camera, and on the
## shoulder walking away, where the body would otherwise hide them.
func _place_carry(v: Dictionary) -> void:
	var cs: Sprite2D = v["carry_spr"]
	match int(v["facing"]):
		0: cs.position = Vector2(-2, -11)
		1: cs.position = Vector2(-6, -11)
		2: cs.position = Vector2(1, -17)
		_: cs.position = Vector2(-9, -17)


func _set_carry(v: Dictionary, good: String, n: int) -> void:
	v["carry"] = good
	v["carry_n"] = n
	var cs: Sprite2D = v["carry_spr"]
	cs.visible = good != ""
	if good != "":
		cs.region_rect = Rect2(int(GOOD_ICON[good]) * 16, 16, 8, 8)


func _move_villagers(dt: float) -> void:
	for v in villagers:
		var spr: Sprite2D = v["spr"]
		if v["state"] != "walk":
			continue
		var node: Node2D = v["node"]
		var step := WALK_SPEED * dt
		while step > 0.0 and not v["path"].is_empty():
			var next: Vector2i = v["path"][0]
			var target: Vector2 = ground.map_to_local(next) + (v["jit"] if terrain.get(next) == Tile.PATH else Vector2.ZERO)
			var to: Vector2 = target - node.position
			# Four iso facings, each drawn (never mirrored): one light for everything.
			if to.length() > 0.5:
				var f := (1 if to.x < 0.0 else 0) + (2 if to.y < 0.0 else 0)
				if f != int(v["facing"]):
					v["facing"] = f
					_place_carry(v)
				v["back"] = f >= 2
			if to.length() <= step:
				node.position = target
				step -= to.length()
				v["at"] = next
				v["path"].pop_front()
			else:
				node.position += to.normalized() * step
				step = 0.0
		var frame := int((anim_time + v["phase"]) * 8.0) % 4
		spr.region_rect = Rect2((int(v["facing"]) * 4 + frame) * 16, (int(v["outfit"]) * 3 + int(v["look"])) * 16, 16, 16)
		if v["path"].is_empty():
			_arrive(v)


func _arrive(v: Dictionary) -> void:
	var here: Vector2i = v["dest"]
	match v["purpose"]:
		"deliver", "fetch", "shop":
			_at_store(v, here)
			return
		"stroll":
			if not _walk(v, v["home"], "home"):
				_send_home_now(v)
			return
	# Everything else ends inside a building.
	v["state"] = "inside"
	v["inside"] = here
	v["at"] = here
	v["node"].visible = false
	if here == v["job"] and occupants.has(here):
		var b: Dictionary = occupants[here]
		var inp: String = BLD[b["type"]].get("inp", "")
		if v["carry"] == inp and inp != "":
			b["input"] += v["carry_n"]
		_set_carry(v, "", 0)
		v["shift"] = 0
	elif here == v["home"] and occupants.has(here):
		if v["carry"] in FOODS:
			occupants[here]["food"] += v["carry_n"]
			if v["carry"] == "bread":
				occupants[here]["bread_t"] = 0
		_set_carry(v, "", 0)
		v["timer"] = rng.randi_range(5, 9)


func _at_store(v: Dictionary, store: Vector2i) -> void:
	var at := ground.map_to_local(store) + Vector2(0, -70)
	if v["carry"] != "":
		stock[v["carry"]] = stock.get(v["carry"], 0) + v["carry_n"]
		_float_text(at, "+%d %s" % [v["carry_n"], v["carry"]])
		_set_carry(v, "", 0)
		_update_stats()
	if v["purpose"] == "shop":
		var food := _take_food(2)
		if food != "":
			_set_carry(v, food, _last_take)
		if not _walk(v, v["home"], "home"):
			_send_home_now(v)
		return
	# Workers bring back what their workplace needs, then go back to work.
	var j: Vector2i = v["job"]
	if not occupants.has(j):
		if not _walk(v, v["home"], "home"):
			_send_home_now(v)
		return
	var b: Dictionary = occupants[j]
	var inp: String = BLD[b["type"]].get("inp", "")
	if inp != "" and b["input"] < 2 and stock.get(inp, 0) > 0:
		var n := mini(2, stock[inp])
		stock[inp] -= n
		_set_carry(v, inp, n)
		_update_stats()
	if not _walk(v, j, "work"):
		_drop_job(v)
		_send_home_now(v)


## Takes up to n food from the stock (bread first). Returns the kind taken, and
## leaves the count in a temporary slot read by the caller via carry_n.
func _take_food(n: int) -> String:
	for f in FOODS:
		if stock.get(f, 0) > 0:
			var k := mini(n, stock[f])
			stock[f] -= k
			_last_take = k
			_update_stats()
			return f
	return ""
var _last_take := 0


func _villager_tick(v: Dictionary) -> void:
	if v["state"] != "inside":
		return
	var here: Vector2i = v["inside"]
	if here == v["home"]:
		v["timer"] -= 1
		if v["timer"] > 0 or _is_night():
			return
		if v["job"] != NONE:
			if not _walk(v, v["job"], "work"):
				_drop_job(v)
			return
		# No job: fetch food for the house if it runs low, or take a stroll.
		var hut: Dictionary = occupants.get(here, {})
		if not hut.is_empty() and hut["food"] < hut["residents"] and _food_in_stock() > 0:
			var s := _nearest_store(here, true)
			if s != NONE and _walk(v, s, "shop"):
				return
		if rng.randf() < 0.5:
			var spot := _random_road_near(here, 7)
			if spot != NONE and _walk(v, spot, "stroll"):
				return
		v["timer"] = rng.randi_range(4, 10)
	elif here == v["job"] and occupants.has(here):
		var b: Dictionary = occupants[here]
		var d: Dictionary = BLD[b["type"]]
		v["shift"] += 1
		if _is_night():
			v["shift"] = 999 # the work day is over
		var inp: String = d.get("inp", "")
		if b["output"] >= 2 or (b["output"] >= 1 and v["shift"] > 20):
			var s := _nearest_store(here)
			if s != NONE:
				var n := mini(b["output"], 3)
				b["output"] -= n
				_set_carry(v, d["out"], n)
				v["deliveries"] += 1
				if _walk(v, s, "deliver"):
					return
				b["output"] += n
				_set_carry(v, "", 0)
			elif not store_warned:
				store_warned = true
				_toast("Build a storehouse so workers can deliver goods")
		elif inp != "" and b["input"] < 1 and b["output"] == 0 and stock.get(inp, 0) > 0 and not _is_night():
			var s := _nearest_store(here)
			if s != NONE and _walk(v, s, "fetch"):
				return
		# End of a shift: go home, picking up food on the way if the house needs it.
		if v["shift"] > 30 or v["deliveries"] >= 3:
			v["deliveries"] = 0
			v["shift"] = 0
			var hut: Dictionary = occupants.get(v["home"], {})
			if not hut.is_empty() and hut["food"] < hut["residents"] and _food_in_stock() > 0:
				var s := _nearest_store(here, true)
				if s != NONE and _walk(v, s, "shop"):
					return
			if not _walk(v, v["home"], "home"):
				_send_home_now(v)


func _food_in_stock() -> int:
	var n := 0
	for f in FOODS:
		n += stock.get(f, 0)
	return n


func _random_road_near(c: Vector2i, radius: int) -> Vector2i:
	var options: Array = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var n := c + Vector2i(dx, dy)
			if terrain.get(n) == Tile.PATH:
				options.append(n)
	if options.is_empty():
		return NONE
	return options[rng.randi() % options.size()]


func _assign_jobs() -> void:
	for c in occupants:
		var b: Dictionary = occupants[c]
		if not BLD.has(b["type"]):
			continue
		var d: Dictionary = BLD[b["type"]]
		if b["workers"].size() >= int(d["workers"]):
			continue
		for v in villagers:
			if b["workers"].size() >= int(d["workers"]):
				break
			if v["job"] != NONE or v["state"] != "inside" or v["inside"] != v["home"]:
				continue
			if not _reachable(v["home"], c):
				continue
			v["job"] = c
			v["timer"] = 1
			_set_outfit(v, int(d["outfit"]))
			b["workers"].append(v)


# ---------------------------------------------------------------- simulation

func _on_tick() -> void:
	tick += 1
	_assign_jobs()
	for v in villagers.duplicate():
		_villager_tick(v)
	var tax := villagers.size() * 0.05
	for c in occupants.keys():
		if not occupants.has(c):
			continue
		var o: Dictionary = occupants[c]
		match o["type"]:
			"hut":
				tax += _hut_tick(c, o)
			"farm":
				_farm_tick(c, o)
			"mill", "bakery", "fisher", "woodcutter", "sawmill", "quarry":
				_work_tick(c, o)
	gold += tax
	_regrow_tick()
	_check_unlocks()
	if tick % AUTOSAVE_TICKS == 0:
		_autosave()
	_update_stats()
	if info_cell != NONE:
		_inspect(info_cell)


func _present(c: Vector2i, o: Dictionary) -> int:
	var n := 0
	for v in o["workers"]:
		if v["state"] == "inside" and v["inside"] == c:
			n += 1
	return n


## Returns the tax this home pays this tick.
func _hut_tick(c: Vector2i, o: Dictionary) -> float:
	var residents := 0
	for v in villagers:
		if v["home"] == c:
			residents += 1
	o["residents"] = residents
	o["food"] = maxf(0.0, o["food"] - residents / float(TICKS_PER_DAY * 2))
	o["bread_t"] += 1
	var fed: bool = o["food"] > 0.0
	var water := _well_near(c)
	var cap: int = HOUSE_CAP[int(o["level"]) - 1]
	(o["smoke"] as CPUParticles2D).emitting = residents > 0
	# The first two settle anywhere; after that a home grows only when its needs are met.
	if residents < cap and _next_to_road(c) and rng.randf() < 0.12:
		if residents < 2 or (fed and water):
			_spawn_villager(c)
			o["food"] += 1.0
			o["residents"] = residents + 1
			_float_text(ground.map_to_local(c) + Vector2(0, -60), "+1")
	# Upgrades: a happy, full home with what it needs grows a storey.
	if _upgrade_needs(c, o).is_empty():
		o["ready"] += 1
		if o["ready"] >= UPGRADE_TICKS:
			o["ready"] = 0
			stock["planks"] -= 4 if o["level"] == 1 else 2
			if o["level"] == 2:
				stock["stone"] -= 4
			_upgrade_house(c, o)
	else:
		o["ready"] = 0
	if not (fed and water):
		return 0.0
	return residents * 0.1 * float(o["level"]) * (1.5 if _market_near(c) else 1.0)


func _check_unlocks() -> void:
	var names: Array = []
	for t in TOOL_INFO:
		if not unlocked.has(t) and population() >= int(TOOL_INFO[t]["unlock"]):
			unlocked[t] = true
			names.append(TOOL_INFO[t]["name"])
	if not names.is_empty():
		_toast("Unlocked: " + ", ".join(names))
		_sfx("unlock", -2.0)
		_refresh_buttons()


func _well_near(c: Vector2i) -> bool:
	for w in occupants:
		if occupants[w]["type"] == "well" and Vector2(w).distance_to(Vector2(c)) <= WELL_RANGE:
			return true
	return false


func _farm_tick(c: Vector2i, o: Dictionary) -> void:
	var present := _present(c, o)
	o["active"] = present > 0
	var harvests := present
	for f in o["fields"]:
		var g: float = field_growth.get(f, 0.0)
		if g >= FIELD_GROW * 2.0:
			if harvests > 0 and o["output"] < OUTPUT_CAP:
				harvests -= 1
				g = 0.0
				o["output"] += 1
				_dust(ground.map_to_local(f), Color("e8c66e"), 8)
		else:
			g += 1.0 if present > 0 else 0.3
		field_growth[f] = g
		var t := Tile.FIELD_SOWN
		if g >= FIELD_GROW * 2.0:
			t = Tile.FIELD_RIPE
		elif g >= FIELD_GROW:
			t = Tile.FIELD_GROWING
		if terrain.get(f) != t:
			_set_terrain(f, t)


func _work_tick(c: Vector2i, o: Dictionary) -> void:
	var d: Dictionary = BLD[o["type"]]
	var present := _present(c, o)
	var inp: String = d.get("inp", "")
	var can: bool = present > 0 and o["output"] < OUTPUT_CAP and (inp == "" or o["input"] >= 1)
	if o["type"] == "woodcutter" and _find_tree(c) == NONE:
		can = false
	o["active"] = can
	if o.has("smoke"):
		(o["smoke"] as CPUParticles2D).emitting = can
	if not can:
		return
	o["progress"] += present
	if o["progress"] >= d["work"]:
		o["progress"] = 0.0
		if inp != "":
			o["input"] -= 1
		if o["type"] == "woodcutter":
			_chop(_find_tree(c))
		o["output"] += d["out_n"]


func _animate_buildings() -> void:
	for c in occupants:
		var o: Dictionary = occupants[c]
		if o["type"] == "mill":
			if o["active"]:
				o["sail_t"] += get_process_delta_time() * speed * 5.0
			(o["sails"] as Sprite2D).region_rect = Rect2((int(o["sail_t"]) % 4) * 64, 0, 64, 64)


func population() -> int:
	return villagers.size()


func _float_text(at: Vector2, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_regular)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", C_CREAM)
	l.add_theme_color_override("font_outline_color", C_OUTLINE)
	l.add_theme_constant_override("outline_size", 4)
	l.scale = Vector2(0.5, 0.5)
	l.position = at - Vector2(10, 0)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 18, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- day, night and sound

func _advance_clock(dt: float) -> void:
	day_time += dt / (DAY_LENGTH * TICK_SECONDS)
	if day_time >= 1.0:
		day_time -= 1.0
		day_num += 1
	darkness = _darkness(day_time)
	grade.color = day_gradient.sample(day_time)
	fireflies.position = cam.position
	fireflies.emission_rect_extents = get_viewport_rect().size / cam.zoom / 2.0
	fireflies.modulate = Color(1, 1, 1) * (darkness * 2.2)
	fireflies.emitting = darkness > 0.3
	if day_icon:
		(day_icon.texture as AtlasTexture).region = Rect2((7 if darkness > 0.5 else 2) * 16, 0, 16, 16)
	if amb_day:
		amb_day.volume_db = linear_to_db(maxf(0.001, (1.0 - darkness) * 0.55))
		amb_night.volume_db = linear_to_db(maxf(0.001, darkness * 0.6))


func _darkness(t: float) -> float:
	if t < 0.2: return 1.0
	if t < 0.3: return 1.0 - smoothstep(0.2, 0.3, t)
	if t < 0.75: return 0.0
	if t < 0.88: return smoothstep(0.75, 0.88, t)
	return 1.0


func _is_night() -> bool:
	return darkness > 0.5


func _add_glow(parent: Node2D, at: Vector2, size: float, kind: String) -> void:
	var g := Sprite2D.new()
	g.texture = tex_glow
	g.material = add_material
	g.position = at
	g.scale = Vector2(size, size * (0.5 if kind == "pool" else 1.0))
	g.modulate = Color(0, 0, 0)
	if kind == "pool":
		g.show_behind_parent = true
	parent.add_child(g)
	glows.append({"node": g, "kind": kind, "phase": rng.randf() * TAU, "owner": null})


func _update_glows() -> void:
	var f := darkness
	var keep: Array = []
	for g in glows:
		var node = g["node"]
		if not is_instance_valid(node):
			continue
		keep.append(g)
		var e := 0.0
		match g["kind"]:
			"flame":
				e = (0.2 + 2.4 * f) * (1.0 + 0.09 * sin(anim_time * 11.0 + g["phase"]) + 0.05 * sin(anim_time * 23.0 + g["phase"]))
			"pool":
				e = 2.0 * f * (1.0 + 0.06 * sin(anim_time * 9.0 + g["phase"]))
			"walker":
				e = 1.6 * f
			"window":
				var o: Dictionary = g["owner"]
				var lit: bool = o["residents"] > 0 if o["type"] == "hut" else (o["workers"].size() > 0 or o["active"])
				e = (2.6 * f if lit else 0.0) * (1.0 + 0.04 * sin(anim_time * 3.0 + g["phase"]))
		(node as CanvasItem).modulate = Color(e, e * 0.72, e * 0.42)
	glows = keep


func _setup_audio() -> void:
	for k in ["music", "day", "night"]:
		(snd[k] as AudioStreamOggVorbis).loop = true
	music_player = AudioStreamPlayer.new()
	music_player.stream = snd["music"]
	music_player.volume_db = -11.0
	add_child(music_player)
	amb_day = AudioStreamPlayer.new()
	amb_day.stream = snd["day"]
	add_child(amb_day)
	amb_night = AudioStreamPlayer.new()
	amb_night.stream = snd["night"]
	add_child(amb_night)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	music_player.play()
	amb_day.play()
	amb_night.play()


func _sfx(name: String, vol_db := 0.0) -> void:
	if muted or sfx_players.is_empty():
		return
	for p in sfx_players:
		if not (p as AudioStreamPlayer).playing:
			p.stream = snd[name]
			p.volume_db = vol_db - 4.0
			p.pitch_scale = rng.randf_range(0.94, 1.06)
			p.play()
			return


func _toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	var icon: TextureRect = mute_button.get_child(0)
	(icon.texture as AtlasTexture).region = Rect2((9 if muted else 8) * 16, 0, 16, 16)


# ---------------------------------------------------------------- inspect

func _inspect(c: Vector2i) -> void:
	if c == NONE or not _is_building(c):
		info_cell = NONE
		info_panel.visible = false
		return
	info_cell = c
	info_panel.visible = true
	var o: Dictionary = occupants[c]
	var d: Dictionary = BLD[o["type"]]
	info_title.text = d["title"]
	var lines: Array = []
	match o["type"]:
		"hut":
			var fed: bool = o["food"] > 0.0
			var cap: int = HOUSE_CAP[int(o["level"]) - 1]
			info_title.text = HOUSE_TITLE[int(o["level"]) - 1]
			lines.append("Residents  %d / %d" % [o["residents"], cap])
			lines.append("Food  %s" % ("%.1f days" % (o["food"] / maxf(1.0, o["residents"])) if fed else "none - hungry"))
			lines.append("Water  %s" % ("a well is near" if _well_near(c) else "no well within 6 tiles"))
			var jobs := 0
			for v in villagers:
				if v["home"] == c and v["job"] != NONE:
					jobs += 1
			lines.append("Working  %d" % jobs)
			lines.append("Bread  %s" % ("fresh" if o["bread_t"] < BREAD_FRESH else "none lately"))
			if _market_near(c):
				lines.append("Market  nearby (+50% tax)")
			if o["residents"] >= 2 and o["residents"] < cap and not (fed and _well_near(c)):
				lines.append("Needs food and water to grow")
			if o["level"] < 3:
				var needs := _upgrade_needs(c, o)
				lines.append("")
				lines.append("Next: %s" % HOUSE_TITLE[int(o["level"])])
				if needs.is_empty():
					lines.append("  upgrading soon")
				else:
					lines.append("  needs " + ", ".join(needs))
		"store":
			lines.append("Village stock")
			for g in STOCK_ORDER:
				lines.append("  %s  %d" % [g.capitalize(), stock[g]])
		"market":
			lines.append("Homes within 8 tiles")
			lines.append("buy food here and pay")
			lines.append("50% more tax.")
			lines.append("Townhouses need one.")
		"well":
			lines.append("Gives water to huts")
			lines.append("within 6 tiles")
		_:
			lines.append("Workers  %d / %d" % [o["workers"].size(), d["workers"]])
			if d.has("inp"):
				lines.append("Uses  %s  (holding %d)" % [d["inp"], o["input"]])
			lines.append("Makes  %s  (ready %d)" % [d["out"], o["output"]])
			if o["type"] == "farm":
				var ripe := 0
				for f in o["fields"]:
					if terrain.get(f) == Tile.FIELD_RIPE:
						ripe += 1
				lines.append("Fields  %d  (ripe %d)" % [o["fields"].size(), ripe])
			lines.append(_status(c, o))
	info_body.text = "\n".join(lines)


func _status(c: Vector2i, o: Dictionary) -> String:
	var d: Dictionary = BLD[o["type"]]
	if o["workers"].is_empty():
		return "Waiting for workers"
	if not _has_store():
		return "Needs a storehouse"
	if o["type"] == "woodcutter" and _find_tree(c) == NONE:
		return "No trees left nearby"
	if o["output"] >= OUTPUT_CAP:
		return "Full - waiting for pickup"
	if d.has("inp") and o["input"] < 1 and stock.get(d["inp"], 0) == 0:
		return "Waiting for %s" % d["inp"]
	if o["active"]:
		return "Working"
	return "Workers on the way"


# ---------------------------------------------------------------- UI

func _icon(index: int, size := 32, atlas := "ui") -> TextureRect:
	var at := AtlasTexture.new()
	at.atlas = tex_icons if atlas == "ui" else tex_goods
	at.region = Rect2(index * 16, 0, 16, 16)
	var tr := TextureRect.new()
	tr.texture = at
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## A 9-slice piece of the oak frame sheet. The sheet is stored at 2x so its
## pixels match the 2x icons; border is the slice margin in screen pixels.
func _frame(region: Rect2, border: int, margin: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex_frame
	sb.region_rect = region
	sb.set_texture_margin_all(border)
	sb.set_content_margin_all(margin)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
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
	theme.set_stylebox("panel", "PanelContainer", _frame(Rect2(0, 0, 48, 48), 10, 14))
	theme.set_color("font_color", "Label", C_PARCHMENT)
	theme.set_color("font_outline_color", "Label", C_OUTLINE)
	theme.set_constant("outline_size", "Label", 0)
	var btn_normal := _frame(Rect2(48, 0, 24, 24), 4, 6)
	var btn_hover := _frame(Rect2(72, 0, 24, 24), 4, 6)
	var btn_pressed := _frame(Rect2(96, 0, 24, 24), 4, 6)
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

	# Top-left: village name, day, gold, people and the stock of goods.
	var top := PanelContainer.new()
	top.position = Vector2(14, 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top.add_child(top_row)
	var title := Label.new()
	title.text = "Hearthvale"
	title.add_theme_font_override("font", font_title)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", C_CREAM)
	top_row.add_child(title)
	top_row.add_child(_separator())
	day_icon = _icon(2, 32)
	lbl_day = _stat(top_row, day_icon, 130)
	lbl_gold = _stat(top_row, _icon(0, 32))
	lbl_pop = _stat(top_row, _icon(1, 32))
	# Below it: the village stock.
	var stock_panel := PanelContainer.new()
	stock_panel.position = Vector2(14, 82)
	stock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stock_panel)
	var stock_row := HBoxContainer.new()
	stock_row.add_theme_constant_override("separation", 10)
	stock_panel.add_child(stock_row)
	for g in STOCK_ORDER:
		stock_labels[g] = _stat(stock_row, _icon(GOOD_ICON[g], 32, "goods"), 30)

	# Top-right: game speed.
	var sp := PanelContainer.new()
	sp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	sp.position = Vector2(-14, 14)
	root.add_child(sp)
	var sp_row := HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 6)
	sp.add_child(sp_row)
	for s in [0, 1, 2, 3]:
		var b := Button.new()
		b.text = "II" if s == 0 else "%dx" % s
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(44, 36)
		b.pressed.connect(_set_speed.bind(s))
		sp_row.add_child(b)
		speed_buttons[s] = b
	mute_button = Button.new()
	mute_button.focus_mode = Control.FOCUS_NONE
	mute_button.custom_minimum_size = Vector2(44, 36)
	mute_button.tooltip_text = "Sound on/off (M)"
	mute_button.pressed.connect(_toggle_mute)
	var mi := _icon(8, 32)
	mute_button.add_child(mi)
	mi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sp_row.add_child(mute_button)
	var menu_b := Button.new()
	menu_b.focus_mode = Control.FOCUS_NONE
	menu_b.custom_minimum_size = Vector2(44, 36)
	menu_b.tooltip_text = "Village ledger: save and load (Esc)"
	menu_b.pressed.connect(_toggle_menu)
	var bi := _icon(10, 32)
	menu_b.add_child(bi)
	bi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sp_row.add_child(menu_b)

	# Right: the inspect panel.
	info_panel = PanelContainer.new()
	info_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info_panel.position = Vector2(-14, 84)
	info_panel.custom_minimum_size = Vector2(260, 0)
	info_panel.visible = false
	root.add_child(info_panel)
	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 4)
	info_panel.add_child(info_vb)
	info_title = Label.new()
	info_title.add_theme_font_override("font", font_title)
	info_title.add_theme_font_size_override("font_size", 30)
	info_title.add_theme_color_override("font_color", C_CREAM)
	info_vb.add_child(info_title)
	info_body = Label.new()
	info_vb.add_child(info_body)

	# Bottom: build bar. Basic tools and categories; a category opens a row of buildings above.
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
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	for t in BASIC_TOOLS:
		hb.add_child(_tool_button(t, TOOL_INFO[t]["key"]))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	hb.add_child(gap)
	for ci in CATS.size():
		var cat: Dictionary = CATS[ci]
		var b := _make_button(cat["icon"], cat["name"], "", str(ci + 4))
		b["button"].pressed.connect(_open_cat.bind(ci))
		hb.add_child(b["button"])
		cat_buttons[ci] = b

	# The category rows float just above the bar.
	sub_panel = PanelContainer.new()
	sub_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sub_panel.position.y -= 126
	sub_panel.visible = false
	root.add_child(sub_panel)
	var stack := VBoxContainer.new()
	sub_panel.add_child(stack)
	for ci in CATS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.visible = false
		stack.add_child(row)
		sub_rows[ci] = row
		var tools: Array = CATS[ci]["tools"]
		for ti in tools.size():
			row.add_child(_tool_button(tools[ti], SUB_KEYS[ti]))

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
	lbl_toast.add_theme_color_override("font_color", C_BAD)
	lbl_toast.add_theme_color_override("font_outline_color", C_OUTLINE)
	lbl_toast.add_theme_constant_override("outline_size", 8)
	lbl_toast.modulate.a = 0.0
	_build_menu(root)
	root.add_child(lbl_toast)


func _make_button(icon: Array, title: String, sub: String, key_text: String) -> Dictionary:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 56)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	b.add_child(row)
	row.add_child(_icon(icon[1], 32, icon[0]))
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -6)
	row.add_child(col)
	var lbl := Label.new()
	lbl.text = title
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(lbl)
	var sub_lbl := Label.new()
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.add_theme_color_override("font_color", C_CREAM)
	sub_lbl.text = sub
	sub_lbl.visible = sub != ""
	col.add_child(sub_lbl)
	var key := Label.new()
	key.text = key_text
	key.add_theme_font_size_override("font_size", 10)
	key.modulate = Color(1, 1, 1, 0.55)
	key.position = Vector2(6, 2)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(key)
	return {"button": b, "label": lbl, "cost": sub_lbl}


func _tool_button(t: Tool, key_text: String) -> Button:
	var info: Dictionary = TOOL_INFO[t]
	var e := _make_button(info["icon"], info["name"], "%d g" % info["cost"] if info["cost"] > 0 else "", key_text)
	var b: Button = e["button"]
	b.tooltip_text = info["hint"]
	b.pressed.connect(_select_tool.bind(t))
	tool_buttons[t] = e
	return b


func _open_cat(ci: int) -> void:
	current_cat = -1 if current_cat == ci else ci
	sub_panel.visible = current_cat >= 0
	for k in sub_rows:
		(sub_rows[k] as Control).visible = k == current_cat
	_refresh_buttons()


func _refresh_buttons() -> void:
	for k in tool_buttons:
		var entry: Dictionary = tool_buttons[k]
		var on: bool = k == current_tool
		(entry["button"] as Button).set_pressed_no_signal(on)
		(entry["label"] as Label).add_theme_color_override("font_color", C_OUTLINE if on else C_PARCHMENT)
		var cost: Label = entry["cost"]
		cost.add_theme_color_override("font_color", C_OUTLINE if on else C_CREAM)
		var info: Dictionary = TOOL_INFO[k]
		if not unlocked.has(k):
			cost.text = "pop %d" % info["unlock"]
			cost.visible = true
			(entry["button"] as Button).modulate = Color(1, 1, 1, 0.45)
		else:
			cost.text = "%d g" % info["cost"] if info["cost"] > 0 else ""
			cost.visible = cost.text != ""
			(entry["button"] as Button).modulate = Color.WHITE
	for ci in cat_buttons:
		var e: Dictionary = cat_buttons[ci]
		var on: bool = ci == current_cat
		(e["button"] as Button).set_pressed_no_signal(on)
		(e["label"] as Label).add_theme_color_override("font_color", C_OUTLINE if on else C_PARCHMENT)


func _separator() -> ColorRect:
	var sep := ColorRect.new()
	sep.color = C_GOLD.darkened(0.3)
	sep.custom_minimum_size = Vector2(3, 28)
	return sep


func _stat(parent: Control, icon: TextureRect, min_width := 36) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	row.add_child(icon)
	var l := Label.new()
	l.add_theme_font_override("font", font_regular)
	l.add_theme_font_size_override("font_size", 30)
	l.custom_minimum_size.x = min_width
	row.add_child(l)
	return l


func _select_tool(t: Tool) -> void:
	if t != current_tool:
		_sfx("click", -10.0)
	if t == Tool.DECOR and current_tool == Tool.DECOR:
		decor_index = (decor_index + 1) % DECOR_CHOICES.size()
	current_tool = t
	for ci in CATS.size():
		if t in CATS[ci]["tools"] and current_cat != ci:
			_open_cat(ci)
	_refresh_buttons()
	lbl_hint.text = TOOL_INFO[t]["hint"]
	if t == Tool.DECOR:
		var pname: String = Prop.keys()[DECOR_CHOICES[decor_index]].capitalize()
		lbl_hint.text = "Decor: %s  ·  click Decor again or press T for the next one" % pname
		ghost.texture = tex_props
		ghost.region_rect = Rect2(int(DECOR_CHOICES[decor_index]) * 32, 0, 32, 40)
		ghost.offset = PROP_OFFSET
	if not unlocked.has(t):
		lbl_hint.text = "Unlocks when %d villagers live in the valley" % TOOL_INFO[t]["unlock"]
	var bld: String = TOOL_INFO[t].get("bld", "")
	if bld == "hut":
		ghost.texture = tex_huts
		ghost.region_rect = Rect2(0, 0, 64, 96)
		ghost.offset = BLD_OFFSET
	elif bld != "":
		ghost.texture = _bld_tex(bld)
		ghost.region_rect = Rect2(int(BLD[bld]["slot"]) * 64, 0, 64, 96)
		ghost.offset = BLD_OFFSET


func _set_speed(s: int) -> void:
	speed = s
	timer.paused = s == 0
	if s > 0:
		timer.wait_time = TICK_SECONDS / s
	for k in speed_buttons:
		(speed_buttons[k] as Button).set_pressed_no_signal(k == s)


func _update_stats() -> void:
	lbl_day.text = "Day %d  %02d:00" % [day_num, int(day_time * 24.0)]
	lbl_gold.text = str(int(gold))
	lbl_pop.text = str(population())
	for g in stock_labels:
		(stock_labels[g] as Label).text = str(stock[g])


func _toast(text: String) -> void:
	lbl_toast.text = text
	toast_time = 2.0
	lbl_toast.modulate.a = 1.0


# ---------------------------------------------------------------- save and load

const SAVE_VERSION := 1
const SAVE_FILES := ["autosave.json", "slot1.json", "slot2.json", "slot3.json"]
const SLOT_NAMES := ["Autosave", "Slot 1", "Slot 2", "Slot 3"]
const AUTOSAVE_TICKS := 60

## Survives a scene reload: what to load next, or that a fresh valley was asked for.
static var pending_load := {}
static var start_fresh := false
## Where saves go; the tests point this at a folder of their own.
static var save_dir := "user://"


func _save_path(slot: int) -> String:
	return save_dir + SAVE_FILES[slot]


func _cell(c: Vector2i) -> Array:
	return [c.x, c.y]


func _vec(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


## Everything needed to rebuild the village, as plain JSON-friendly data.
func _snapshot() -> Dictionary:
	var ter := PackedByteArray()
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			ter.append(int(terrain.get(Vector2i(x, y), Tile.GRASS)))
	var objs: Array = []
	for c in occupants:
		var o: Dictionary = occupants[c]
		var e := {"c": _cell(c), "t": o["type"]}
		match o["type"]:
			"tree":
				e["k"] = o["kind"]
				e["n"] = [o["nudge"].x, o["nudge"].y]
				e["f"] = o["flip"]
			"decor":
				e["k"] = o["kind"]
				e["n"] = [o["nudge"].x, o["nudge"].y]
			_:
				for key in ["variant", "level", "input", "output", "progress", "food", "bread_t", "ready"]:
					e[key] = o[key]
				e["sail_t"] = o.get("sail_t", 0.0)
				e["fields"] = o["fields"].map(_cell)
		objs.append(e)
	var vs: Array = []
	for v in villagers:
		vs.append({
			"home": _cell(v["home"]), "job": _cell(v["job"]), "outfit": v["outfit"],
			"state": v["state"], "inside": _cell(v["inside"]), "at": _cell(v["at"]), "dest": _cell(v["dest"]),
			"path": v["path"].map(_cell), "purpose": v["purpose"], "carry": v["carry"], "carry_n": v["carry_n"],
			"timer": v["timer"], "shift": v["shift"], "deliveries": v["deliveries"],
			"jit": [v["jit"].x, v["jit"].y], "phase": v["phase"], "back": v["back"],
			"facing": v["facing"], "look": v["look"],
			"pos": [v["node"].position.x, v["node"].position.y],
		})
	var growth: Array = []
	for f in field_growth:
		growth.append([f.x, f.y, field_growth[f]])
	var rg: Array = []
	for n in regrow:
		rg.append([n.x, n.y, regrow[n]])
	return {
		"version": SAVE_VERSION,
		"meta": {"day": day_num, "pop": population(), "gold": int(gold), "time": int(Time.get_unix_time_from_system())},
		"terrain": Marshalls.raw_to_base64(ter),
		"objects": objs, "villagers": vs, "growth": growth, "regrow": rg,
		"stock": stock, "gold": gold, "tick": tick, "day_num": day_num, "day_time": day_time,
		"unlocked": unlocked.keys(), "decor_index": decor_index, "store_warned": store_warned,
		"cam": [cam.position.x, cam.position.y], "zoom": zoom_index, "speed": speed,
		"rng": str(rng.state),
	}


## Rebuilds the village from a snapshot, on an empty world.
func _apply_snapshot(d: Dictionary) -> void:
	var ter := Marshalls.base64_to_raw(d["terrain"])
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			_set_terrain(Vector2i(x, y), ter[y * MAP_SIZE.x + x] as Tile)
	for e in d["objects"]:
		var c := _vec(e["c"])
		match String(e["t"]):
			"tree":
				_place_tree(c, int(e["k"]) as Veg, e)
			"decor":
				_place_prop(c, int(e["k"]) as Prop, Vector2.ZERO, e)
			var kind:
				if not BLD.has(kind):
					continue
				var o := _add_building(c, kind, false, int(e["variant"]))
				for key in ["level", "input", "output", "bread_t", "ready"]:
					o[key] = int(e[key])
				for key in ["progress", "food"]:
					o[key] = float(e[key])
				if o.has("sail_t"):
					o["sail_t"] = float(e.get("sail_t", 0.0))
				for f in e["fields"]:
					var fc := _vec(f)
					o["fields"].append(fc)
					field_owner[fc] = c
				if kind == "hut" and o["level"] > 1:
					_set_house_look(o)
	for g in d["growth"]:
		field_growth[Vector2i(int(g[0]), int(g[1]))] = float(g[2])
	for r in d["regrow"]:
		regrow[Vector2i(int(r[0]), int(r[1]))] = int(r[2])
	for sv in d["villagers"]:
		var v := _make_villager(_vec(sv["home"]))
		for key in ["job", "inside", "at", "dest"]:
			v[key] = _vec(sv[key])
		v["path"] = sv["path"].map(_vec)
		for key in ["outfit", "timer", "shift", "deliveries"]:
			v[key] = int(sv[key])
		v["state"] = String(sv["state"])
		v["purpose"] = String(sv["purpose"])
		v["phase"] = float(sv["phase"])
		v["back"] = bool(sv["back"])
		v["facing"] = int(sv.get("facing", 2 if v["back"] else 0))
		v["look"] = int(sv.get("look", v["look"]))
		_place_carry(v)
		v["jit"] = Vector2(sv["jit"][0], sv["jit"][1])
		_set_carry(v, String(sv["carry"]), int(sv["carry_n"]))
		v["node"].position = Vector2(sv["pos"][0], sv["pos"][1])
		v["node"].visible = v["state"] == "walk"
		var j: Vector2i = v["job"]
		if j != NONE:
			if occupants.has(j) and BLD.has(occupants[j]["type"]):
				occupants[j]["workers"].append(v)
			else:
				_drop_job(v)
	for c in occupants:
		var o: Dictionary = occupants[c]
		if o["type"] == "hut":
			o["residents"] = villagers.filter(func(v): return v["home"] == c).size()
			(o["smoke"] as CPUParticles2D).emitting = o["residents"] > 0
	for g in d["stock"]:
		stock[g] = int(d["stock"][g])
	gold = float(d["gold"])
	tick = int(d["tick"])
	day_num = int(d["day_num"])
	day_time = float(d["day_time"])
	darkness = _darkness(day_time)
	unlocked.clear()
	for t in d["unlocked"]:
		unlocked[int(t)] = true
	decor_index = int(d.get("decor_index", 0))
	store_warned = bool(d.get("store_warned", false))
	cam.position = Vector2(d["cam"][0], d["cam"][1])
	zoom_index = int(d.get("zoom", 1))
	_zoom(0)
	# Last, since rebuilding the world draws random numbers of its own.
	rng.state = String(d.get("rng", "0")).to_int()


func _save_to(slot: int) -> bool:
	var text := JSON.stringify(_snapshot())
	var ok := false
	DirAccess.make_dir_recursive_absolute(save_dir)
	var f := FileAccess.open(_save_path(slot), FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
		ok = true
	# In a browser, user:// reaches IndexedDB a moment later; localStorage keeps
	# a copy at once, so a save just before the tab closes is not lost.
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("(function(){try{localStorage.setItem(%s,%s);return 1}catch(e){return 0}})()" % [JSON.stringify(_web_key(slot)), JSON.stringify(text)], true)
		ok = ok or int(r if r != null else 0) == 1
	return ok


func _web_key(slot: int) -> String:
	return "hearthvale/" + SAVE_FILES[slot]


func _web_storage_ok() -> bool:
	if not OS.has_feature("web"):
		return false
	var r = JavaScriptBridge.eval("(function(){try{localStorage.setItem('hearthvale/probe','1');localStorage.removeItem('hearthvale/probe');return 1}catch(e){return 0}})()", true)
	return r != null and int(r) == 1


func _parse_save(text) -> Dictionary:
	if typeof(text) != TYPE_STRING or text == "":
		return {}
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != SAVE_VERSION:
		return {}
	return data


## The newest readable copy of a slot: the file, or in a browser its localStorage copy.
func _read_save(slot: int) -> Dictionary:
	var best := {}
	if FileAccess.file_exists(_save_path(slot)):
		best = _parse_save(FileAccess.get_file_as_string(_save_path(slot)))
	if OS.has_feature("web"):
		var other := _parse_save(JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)}catch(e){return null}})()" % JSON.stringify(_web_key(slot)), true))
		if not other.is_empty() and (best.is_empty() or int(other["meta"]["time"]) >= int(best["meta"]["time"])):
			best = other
	return best


func _load_from(slot: int) -> void:
	var data := _read_save(slot)
	if data.is_empty():
		_toast("That save can't be read")
		return
	pending_load = data
	get_tree().reload_current_scene()


func _new_village() -> void:
	start_fresh = true
	pending_load = {}
	get_tree().reload_current_scene()


func _autosave() -> void:
	if population() > 0 or tick > 30:
		_save_to(0)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if cam != null:
			_autosave()


# ---------------------------------------------------------------- village menu

var menu_panel: PanelContainer
var menu_shade: ColorRect
var menu_rows: Array = [] # per slot: {info: Label, save: Button, load: Button}
var menu_note: Label
var new_button: Button
var speed_before_menu := 1
var new_confirm := false


func menu_panel_open() -> bool:
	return menu_panel != null and menu_panel.visible


func _build_menu(root: Control) -> void:
	# A dim backdrop keeps clicks off the village while the ledger is open.
	menu_shade = ColorRect.new()
	menu_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_shade.color = Color(0.07, 0.04, 0.1, 0.55)
	menu_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_shade.visible = false
	menu_shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _toggle_menu())
	root.add_child(menu_shade)
	menu_panel = PanelContainer.new()
	menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	menu_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu_panel.custom_minimum_size = Vector2(520, 0)
	menu_panel.visible = false
	root.add_child(menu_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	menu_panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(_icon(10, 32))
	var title := Label.new()
	title.text = "Village Ledger"
	title.add_theme_font_override("font", font_title)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", C_CREAM)
	head.add_child(title)
	for slot in SAVE_FILES.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)
		var name_lbl := Label.new()
		name_lbl.text = SLOT_NAMES[slot]
		name_lbl.custom_minimum_size.x = 96
		name_lbl.add_theme_color_override("font_color", C_CREAM)
		row.add_child(name_lbl)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var save_b := _menu_button("Save")
		save_b.pressed.connect(_on_menu_save.bind(slot))
		save_b.visible = slot > 0
		row.add_child(save_b)
		var load_b := _menu_button("Load")
		load_b.pressed.connect(_load_from.bind(slot))
		row.add_child(load_b)
		menu_rows.append({"info": info, "save": save_b, "load": load_b})
	menu_note = Label.new()
	menu_note.add_theme_font_size_override("font_size", 16)
	menu_note.modulate = Color(1, 0.92, 0.8, 0.75)
	menu_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	menu_note.custom_minimum_size.x = 500
	vb.add_child(menu_note)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot)
	new_button = _menu_button("New village")
	new_button.pressed.connect(_on_menu_new)
	foot.add_child(new_button)
	var close := _menu_button("Back to the village")
	close.pressed.connect(_toggle_menu)
	foot.add_child(close)


func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 36)
	return b


func _toggle_menu() -> void:
	var open := not menu_panel.visible
	menu_panel.visible = open
	menu_shade.visible = open
	new_confirm = false
	if open:
		speed_before_menu = speed
		_set_speed(0)
		_inspect(NONE)
		_refresh_menu()
	else:
		_set_speed(speed_before_menu)
	_sfx("click", -10.0)


func _refresh_menu() -> void:
	var now := int(Time.get_unix_time_from_system())
	for slot in menu_rows.size():
		var r: Dictionary = menu_rows[slot]
		var data := _read_save(slot)
		(r["load"] as Button).disabled = data.is_empty()
		if data.is_empty():
			(r["info"] as Label).text = "empty"
		else:
			var m: Dictionary = data["meta"]
			(r["info"] as Label).text = "Day %d  ·  %d villagers  ·  %s" % [m["day"], m["pop"], _ago(now - int(m["time"]))]
	new_button.text = "New village"
	if OS.is_userfs_persistent() or _web_storage_ok():
		menu_note.text = "The village saves itself every minute and when you leave. Esc opens this ledger."
	else:
		menu_note.text = "This browser won't keep saves after the page closes, so saves last only while it stays open."


func _ago(seconds: int) -> String:
	if seconds < 60: return "just now"
	if seconds < 3600: return "%d min ago" % (seconds / 60)
	if seconds < 86400: return "%d h ago" % (seconds / 3600)
	return "%d days ago" % (seconds / 86400)


func _on_menu_save(slot: int) -> void:
	if _save_to(slot):
		_toast("Saved to %s" % SLOT_NAMES[slot])
		_sfx("coin", -6.0)
	else:
		_toast("Could not save")
	_refresh_menu()


func _on_menu_new() -> void:
	if not new_confirm:
		new_confirm = true
		new_button.text = "Sure? Click again"
		return
	_new_village()
