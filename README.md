# Hearthvale

A cozy medieval pixel-art village builder made with Godot 4.8. The design is in `city-builder-prompt.md`.

## Milestone 1 (done)
- 48×48 isometric valley (64×32 tiles) with lakes and forests
- Camera: right/middle-drag or WASD/arrows to pan, mouse wheel or +/− to zoom (1×–4×, pixel-perfect)
- Tools: 1 Pan · 2 Road (drag to paint) · 3 Hut (must touch a road) · 4 Clear
- Villagers move into connected huts and pay taxes

## Milestone 2 (done)
- Villagers walk the paths (AStarGrid2D over path tiles) with 4-frame walk cycles and outfits per job
- Jobs: idle villagers take jobs at reachable workplaces; workers carry goods to the storehouse and fetch inputs
- Food chain: Wheat Farm (fields grow sown → green → ripe) → Windmill (flour, turning sails) → Bakery (bread, chimney smoke); Fisher's Hut beside water
- Homes: food fetched from the storehouse, water from a well within 6 tiles; huts fill past 2 only when fed and watered
- Click a building with Look to inspect it; speed controls (pause, 1×, 2×, 3×; Space pauses)

## Milestone 3 (done)
- Materials: Woodcutter (chops trees within 4 tiles and they grow back) → logs → Sawmill → planks; Quarry → stone
- Homes upgrade: Hut (4) → Cottage (6, needs bread and 4 planks) → Townhouse (8, also needs a market nearby, 4 stone and 2 planks)
- Market: homes within 8 tiles shop there and pay 50% more tax
- Unlocks by population: Mill, Bakery, Sawmill at 10 · Decor at 15 · Quarry, Market at 20
- Build bar by category: 1 Look · 2 Path · 3 Clear · 4 Homes · 5 Food · 6 Materials · 7 Town, then Q/W/E/R for the open category's buildings; T cycles decorations
- `godot --headless -s res://tests/sim_test.gd` runs a headless economy check

## Milestone 4 (done)
- Day and night: a day lasts 4 minutes at 1×, with dawn, dusk and night colour grades; the clock shows the hour with a sun or moon
- Lights: windows glow after dusk, and torches, lanterns and campfires cast warm pools; villagers carry lanterns at night
- Life at night: villagers head home after dark and work starts again at dawn; fireflies come out and the water twinkles
- Sound: lute music, day ambience (birds, wind) and night ambience (crickets, owl) crossfade with the light, plus sounds for building, roads, demolishing, upgrades and unlocks
- M or the speaker button mutes; `python3 tools/make_sounds.py` regenerates every sound in `assets/audio/`

## Milestone 5 (done)
- Save and load: the whole village (map, buildings, fields, stock, villagers mid-walk, time of day) is saved as JSON
- An autosave every minute of play and when the window closes or loses focus; the game picks up from it when it starts
- The Village Ledger (the book button, or Esc) has the autosave and 3 slots to save to and load from, and starts a new village
- Saves live in `user://`: `~/.local/share/Hearthvale` on Linux, `%APPDATA%\Hearthvale` on Windows, `~/Library/Application Support/Hearthvale` on macOS; in a browser, IndexedDB with a copy in localStorage
- Desktop builds for Linux, Windows and macOS (the macOS build is unsigned: right-click, Open the first time)
- `godot --headless -s res://tests/save_test.gd` checks that a saved village loads back exactly

## Build
```bash
godot --headless --import
godot --headless --export-release "Web" build/web/index.html
godot --headless --export-release "Linux" build/linux/Hearthvale.x86_64
godot --headless --export-release "Windows" build/windows/Hearthvale.exe
godot --headless --export-release "macOS" build/macos/Hearthvale.zip
```
Art is drawn in Pixelwright (project "Hearthvale") and exported to `assets/art/`.
