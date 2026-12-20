# Build prompt: Hearthvale, a cozy medieval pixel-art village builder

## Goal
Build an original, relaxed isometric village-building game in **Godot 4** with pixel art. The player grows a small hamlet into a thriving medieval village. There is no fail state: the fun is in placing, watching the village grow and unlocking new buildings.

## Settings you chose
| Setting | Choice |
|---|---|
| Engine | Godot 4 (GDScript) |
| View | Isometric, 2:1 diamond tiles |
| Tile size | 64×32 px base tile (buildings can be taller) |
| Theme | Medieval village |
| Gameplay | Relaxed sandbox, no bankruptcy or game over |
| Platforms | Web (HTML5 export, published as a playable link) and desktop (Windows, macOS and Linux) |
| Version 1 features | Walking villagers, day/night cycle, resource chains, save and load |

## Core loop
1. Place **roads** (dirt path, later cobblestone).
2. Place **houses**, and villagers move in.
3. Villagers take jobs at production buildings connected by road.
4. Production chains create goods, and goods satisfy house needs.
5. Houses whose needs are met **upgrade** (hut → cottage → townhouse), so more villagers move in.
6. Reaching population milestones **unlocks** new buildings and decorations.

## Resource chains (version 1)
- **Food:** Wheat Farm → Windmill (flour) → Bakery (bread). Fisher's Hut (fish) is a second food source.
- **Building materials:** Woodcutter (logs) → Sawmill (planks). Quarry (stone).
- **Comfort:** Well (water). Market (gives houses within its radius access to goods).
- **Upgrade needs:** Hut needs water and food. Cottage also needs bread, plus planks to build. Townhouse also needs the market and stone.
- **Storage:** a Storehouse collects goods. Carts or villagers carry goods along roads (shown visually).

## Buildings and art list (Pixelwright, 64×32 iso grid)
- **Terrain tileset (autotiled):** grass, dirt path, cobblestone road, water and shoreline, forest, rocky ground, farmland.
- **Buildings:** Town Center, Hut, Cottage, Townhouse, Well, Wheat Farm (field tiles), Windmill (animated sails), Bakery (chimney smoke), Woodcutter, Sawmill, Quarry, Fisher's Hut, Storehouse, Market.
- **Decorations:** trees (with gentle sway), flowers, fences, lanterns and torches (glow at night), benches, a fountain.
- **Villagers:** a rigged character with walk animations in 4 iso facings, plus 2–3 outfit colour variants (farmer, baker, woodcutter).
- **UI:** build menu icons, resource icons (wheat, flour, bread, fish, logs, planks, stone, water), a pixel font panel frame.
- **Export:** Godot 4 format from Pixelwright (sprite sheets plus a Godot TileSet).

## Systems in Godot
- **Map:** `TileMapLayer` in isometric mode, about 64×64 tiles to start, with camera pan (drag, WASD or edge scrolling) and zoom (mouse wheel or pinch) using integer pixel scaling.
- **Building placement:** ghost preview, green or red validity tint, rotation where it makes sense, a bulldoze tool and Y-sort for correct depth.
- **Road pathfinding:** `AStarGrid2D` over road tiles. Villagers walk home → work → market.
- **Simulation:** fixed tick (for example every 0.5 s of game time), with speed controls for pause, 1×, 2× and 3×.
- **Day/night cycle:** a `CanvasModulate` colour curve over a day of about 4 minutes, `PointLight2D` on torches and windows at night, and villagers who go home at night.
- **Save and load:** JSON save of the map, buildings, stock, villagers and time, with an autosave and 3 manual slots. Web builds use `user://`, which maps to IndexedDB.
- **UI:** top bar (population, resources, day and time, speed), bottom build menu by category, building info popup (workers, input and output, needs), and toasts when something unlocks.

## Feel and polish
- A soft "pop" squash animation when you place a building.
- Smoke from the bakery chimney, windmill sails turning, a shimmer on the water.
- Gentle ambient sound and building sounds from SoundWeaver or VidAssets, if installed.
- A cozy palette: warm greens, ochre thatch and soft blue water at night.

## Milestones
1. **Foundation:** Godot project, iso map, camera, terrain tileset, road and house placement, web export working.
2. **Living village:** villagers with pathfinding, jobs, and the food chain.
3. **Growth:** materials chain, house upgrades, unlocks, market.
4. **Atmosphere:** day/night, lights, animations, sound.
5. **Persistence and shipping:** save and load, desktop exports, and the web build published as a link.

## Constraints
- Everything original: no names, art or layouts from existing games.
- Pixel-perfect rendering: nearest-neighbour filtering, snapped camera, whole-pixel scaling.
- Code in a git repo, committed after each milestone.
