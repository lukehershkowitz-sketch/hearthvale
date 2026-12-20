# Art overhaul prompt: a cleaner, better-looking Hearthvale

## Goal
Redraw Hearthvale's pixel art so the village looks clean, deliberate and cozy, like one artist drew it all on purpose. Keep the game's scale, its isometric 64×32 grid and how it plays. Every sprite is redrawn in Pixelwright (project "Hearthvale") and exported into `assets/art/`.

The test of success: a screenshot at 2× zoom reads at a glance. You can tell what each building is from its shape alone, villagers stand out from the ground, and nothing looks noisy, flat or out of place.

## What is wrong with the current art
An honest audit of the sheets in `assets/art/`:

1. **Noisy textures.** Roofs (thatch, tiles, shingles), grass and paths are scattered single-pixel speckle. At game size this reads as static rather than material.
2. **Heavy, uniform outlines.** Every edge, including timber framing, window frames and roof courses, uses the same near-black outline. Buildings look busy and dark-edged, and interior detail competes with the silhouette.
3. **Weak, inconsistent lighting.** Wall faces often sit at almost the same value, so buildings look flat. On some sprites the right face is lighter than the left, which contradicts the top-left light used elsewhere.
4. **Mixed projections.** Some props are isometric (crate, bench, fence) while others are drawn front-on (barrel, signpost, bucket, torch). The villagers face only front or back and are mirrored for left and right, so they never really walk along the iso axes.
5. **Unclear silhouettes.** The windmill reads as a lighthouse. The sawmill reads as a table. The quarry is a grey blob. The fisher's hut and the storehouse are both brown barns. The bakery has no oven or sign.
6. **Value soup.** Grass, roofs, walls and villagers all sit in the same mid-tones. The saturated grass dominates the screen, and the brown settler villager disappears into the dirt paths.
7. **Hard tile edges.** Paths, fields and water are plain diamonds with no edges or transitions, so roads look like a checkerboard of stickers rather than worn ground. The thick dirt sides on every terrain block make the map look like floating cubes.
8. **Flat colour ramps.** Most ramps only change lightness. Shadows go grey or muddy instead of shifting cool, and highlights don't warm up.
9. **Inconsistent scale and detail.** The well, a hut and a townhouse all use different pixel densities and different door and window sizes. Icons mix flat, 3/4 and iso views.

## Principles from the research
These are the rules the overhaul follows. Sources are listed at the end.

- **2:1 lines, drawn in pairs.** Every edge on the ground plane steps two pixels across for one down (about 26.6°, not 30°). Draw edges as clean pairs (`..##..##`), never single steps, so they don't look jagged. Diamonds have an even width so the two halves meet on a pixel boundary.
- **One light for everything: top-left.** Top faces get the lightest step of a ramp, left faces the middle step, right faces the darkest step. This applies to every building, prop, tree, icon and character, with no exceptions.
- **Details follow the face.** Planks, courses, beams and window rows run down-right at 2:1 on left faces and down-left on right faces. Verticals stay vertical.
- **Hue-shifted ramps.** Shadows move toward blue or purple, and highlights move toward yellow or orange. Saturation peaks in the middle of a ramp. A ramp that only changes lightness looks muddy and lifeless.
- **Few shades per material.** Use 3 to 4 steps per material (5 at most for a large surface like a roof). Use 6 to 8 colours or fewer for a 16×16 icon.
- **Selective outlines (sel-out).** Keep a dark outline on the outer silhouette, but outline each edge in a darker step of the colour it borders, not a single black. Interior lines (beams, window frames, roof courses) use a darker step of their own material. They don't use the outline colour, and they can fade lighter toward their ends. Nothing is pure black.
- **Clusters, not speckle.** Texture is built from deliberate groups of 2 to 4 pixels arranged in courses (rows of tiles, bundles of thatch, planks, stones), never random single pixels. Lone pixels are allowed only as highlights. Large calm areas give the eye a place to rest.
- **No pillow shading, no banding.** Shade from the form and the light, not by tracing the outline inward. Avoid parallel stacked lines of equal length. Use anti-aliasing by hand and sparingly, only to soften a stepped curve, and never on the outer edge.
- **Avoid dithering on small sprites.** It is noise at this size. Allow at most a few 2-pixel transitions on large surfaces such as the terrain blocks' sides.
- **Silhouette first.** Every building, prop and icon must be identifiable as a solid black shape. Check this before adding colour.
- **Value hierarchy.** The things the player interacts with (villagers, the building being placed, goods being carried) get the strongest value contrast and saturation. Scenery (grass, paths, distant trees) is pushed back: lower contrast and less saturation. Check every screenshot in greyscale.

## Art direction
- **Mood:** a warm late-summer afternoon in an English or northern-French village around 1350 to 1450. Cozy, lived-in and tidy, a little storybook, never grim.
- **Materials:** wattle and daub panels in limewash cream, oak timber framing, stone footings, thatch on cottages, wooden shingles, clay tiles and stone slate on better houses, plus hanging signs, barrels, carts and drying racks.
- **Contrast:** light, creamy walls and mid-dark roofs against a calmer, less saturated green ground. Villagers wear brighter, saturated clothes with a dark outline so they pop.
- **Colour:** keep a palette of about 48 to 56 colours, built as named hue-shifted ramps. Rebuild the current palette: keep the ramp names the code and other sheets use (outline, wood, thatch, slate, terra, plaster, stone, water, grass, leaf, fire, gold, cloth, skin), merge near-duplicates, and hue-shift every ramp. Pull the grass two steps toward olive and down in saturation, so the buildings and villagers carry the colour.
- **Reference feel (study, don't copy):** classic 90s isometric city builders for their readable building shapes; modern 2.5D pixel strategy games for their warm palettes and clean sel-out; cozy farming games for their friendly proportions. Look at what makes them read, then draw everything new.

## Scale and proportion rules
- **Villager:** 16×16 cell, about 12 px tall from feet to top of head. Every door and window is sized against that.
- **Doors:** 6 px wide and 11 to 12 px tall, always with a frame, a darker recess, and a lintel or step.
- **Windows:** 3×4 or 4×5 px, with a frame, a sill, and shutters or leaded panes on the bigger houses. The lit pane uses only the night-glow colours (see Engine constraints) so windows glow at night.
- **Storeys:** about 18 px of wall per storey. A hut is 1 storey, a cottage 1.5 (with a loft dormer), a townhouse 2 to 2.5, jettied over a stone ground floor.
- **Footprint:** a building's base fills its 64×32 diamond, with a 2 to 4 px margin so neighbours don't touch. Roof overhangs may cross the margin by 2 to 3 px.
- **Pixel density:** one art pixel is one game pixel everywhere. No sprite may be drawn at a different scale.

## The asset list

### Terrain (`terrain_blocks.png`, 64×48 blocks)
- **Grass:** 4 variants, calmer and more olive. Each has 2 to 3 sparse clusters (clover, tufts, a few flowers) on a flat field. Use no more than 3 green values per tile.
- **Earth sides:** reduce them to a 4 to 6 px lip. They show mostly at the map edge, in calm horizontal strata with a dark line at the very bottom.
- **Dirt path:** worn ground with two faint wheel-rut lines along the 2:1 axis and a few small stones. Add **edge pieces** so a path's border fades into the grass with a ragged 2-pixel edge. They can be autotiled, or drawn as a set of 16 edge masks the engine picks from neighbours.
- **Cobblestone:** rounded stones in courses following the 2:1 axis, with mortar one step darker.
- **Water:** a shallow-to-deep gradient in 3 values, plus a **shoreline** with a 2-pixel lighter foam edge and wet sand. Keep the shader's surface colour (see Engine constraints).
- **Fields:** sown, growing and ripe furrows running along one iso axis, with soil one step warmer than the path.

### Buildings (64×96, base on the bottom diamond)
Each building needs one feature that identifies it from its outline alone:

| Building | Must read as | Key details |
|---|---|---|
| Hut (4 variants) | a small thatched cottage | low walls, a steep thatched roof with a rounded ridge, one chimney, wattle and daub panels, a stone footing |
| Cottage (2 variants) | a bigger, tidier home | timber frame, a dormer in the roof, shingle or clay-tile roof, a flower box |
| Townhouse (2 variants) | a tall town home | stone ground floor, jettied timber upper floor, slate or tile roof, 2 chimneys, a hanging lantern |
| Storehouse | a barn for the village's goods | wide gable, big double doors, a hoist beam with a rope, crates outside |
| Windmill | a post mill | a timber body on a post and trestle, a ladder, and the 4 sails on their own 4-frame sheet. It must not look like a tower |
| Bakery | a bakehouse | a domed clay oven built onto the side, a hanging bread sign, a smoking chimney |
| Fisher's hut | a hut by the water | a small shack on stilts, nets drying on poles, a small boat or basket |
| Well | a village well | a round stone ring, a small shingled roof on two posts, a bucket on a winch |
| Farm | a farmstead | a small barn with a hayloft door, a fenced corner and a hay pile. The fields are separate tiles |
| Woodcutter | a woodcutter's lodge | a log cabin, a chopping block with an axe, a stacked woodpile |
| Sawmill | a saw pit | an open timber shed over a log on trestles, a two-man saw, a plank stack |
| Quarry | a stone pit | a cut stone face in steps, a wooden crane or sheerlegs, squared blocks on a sledge |
| Market | a market square | 2 to 3 striped stalls with goods (bread, fish, cloth), a market cross or a small post |

Every building also has its **window overlay** for night, drawn in the night-glow colours. Draw upgrade levels as a family: the same footprint and door position, growing upward.

### Props (32×32, all isometric)
Redraw every prop in the iso projection with the same light: crate, barrel (an ellipse top on the 2:1 axis), sacks, hay pile, log pile, torch, banner, signpost (arms along the iso axes), bench, bucket, pots, campfire, rocks, lantern post, flower bed and fence (pieces along both iso axes). Each prop uses at most 3 materials and 8 colours.

### Vegetation (64×64)
- **Oak, autumn oak and birch:** 3 to 5 big leaf clusters, each lit top-left with a highlight cluster and a cool shadow cluster. No even blobs. A visible trunk base with roots.
- **Pine:** layered boughs with a jagged sawtooth edge, shaded per tier, not a flat triangle.
- **Cypress, bush, stump, rocks and pumpkins:** the same cluster rules.
- Trees keep their wind sway, so put the heaviest detail low and keep the canopy edge clean.

### Villagers (16×16 cells)
- **4 real iso facings** (SE, SW, NE, NW) instead of front and back mirrored, with 4 walk frames each.
- **Proportions:** a big head (5 to 6 px), a readable body colour block, and dark feet. A dark outline all round so they read against grass and paths.
- **Outfits by job:** settler (undyed tunic), farmer (straw hat, green), baker (white apron and cap), fisher (blue, rolled sleeves), woodcutter (red hood), quarry worker (grey with a leather apron), plus 2 skin and 3 hair variants.
- **Carried goods:** an 8×8 version of each icon, held in front.

### Icons (16×16 goods, 16×16 UI)
- One consistent view for all goods icons: front-on with a slight 3/4 top, lit top-left, 1 px outline, 6 to 8 colours, and a big readable shape that fills about 12×12 of the cell.
- Building icons for the build bar are tiny iso portraits of the new buildings, so a building and its icon match.
- UI icons (sun, moon, coin, people, sound, ledger) use the same outline and light.

### UI frame
- A 9-slice panel in dark oak with a thin gold inner line and riveted corners, to replace the flat `StyleBoxFlat` panels. Buttons get a pressed and a hover state from the same set.

## Workflow in Pixelwright
1. **Palette first.** Rebuild the palette as hue-shifted ramps (above). Show the ramps as a swatch strip and check them in greyscale.
2. **Style tile.** Before redrawing anything else, draw one complete scene sample: one hut, one cottage, a path with edges, grass, a tree, a barrel and two villagers. Compare it side by side with the current art at 2× and in greyscale, and get approval before rolling out.
3. **Roll out by sheet**, keeping each sheet's layout (see Engine constraints): terrain, then huts and houses, then production buildings, then props and vegetation, then villagers, then icons and UI.
4. **For each sprite:** silhouette, then flat base colours, then light (top-left, three faces), then sel-out, then texture clusters, then details. Run `project_audit` and fix strays, jaggies and outline gaps. Check `render_preview` with `view: "value"` and `view: "silhouette"`.
5. **In-game check after each sheet:** export, then screenshot the web build at 1× and 2×, by day and at night, next to the previous version.

## Engine constraints (so the code keeps working)
- **Same sheet sizes and slots,** or update `scripts/main.gd` to match:
  - `terrain_blocks.png`: 64×48 cells in `Tile` enum order.
  - `huts_v2.png`: 64×64 ×4. A redraw may move huts to 64×96 if `SPRITE_OFFSET` for huts is updated.
  - `buildings_m2.png`: 64×96 slots, storehouse, windmill, bakery, fisher, well, farm.
  - `buildings_m3.png`: woodcutter, sawmill, quarry, market.
  - `houses_m3.png`: cottage ×2, townhouse ×2.
  - `mill_sails.png`: 64×64 ×4 frames, hub at (32, 32), drawn at (0, −50) from the mill's ground point.
  - `props_v2.png`: 32×32 in `Prop` enum order.
  - `vegetation.png` and `nature_b.png`: 64×64 in `Veg` enum order.
  - `villagers.png`: 16×16 cells. Today it is 8 columns (4 front walk, 4 back walk) by one row per outfit. **Moving to 4 iso facings changes this to 16 columns,** and `_move_villagers` must pick the facing from the walk direction.
  - `goods_icons.png`: 16×16 icons on the top row, with 8×8 carried versions at y = 16.
  - `ui_icons.png`: 16×16 in a row.
- **Ground points:** the anchor offsets stay `SPRITE_OFFSET` (−32, −48), `BLD_OFFSET` (−32, −80), `PROP_OFFSET` (−16, −26) and `VILLAGER_OFFSET` (−8, −15). The base of each sprite sits on the same spot.
- **Night glow:** lit windows and flames are found by exact colour. Window panes and fire must use only `d39b3a`, `f3d27a`, `f6a23a`, `ffe08a` and `e0612a` (`WINDOW_COLOURS`). No other pixel in a building sheet may use those colours, or it will glow. If the palette changes these, update `WINDOW_COLOURS` to match.
- **Water shimmer:** the shader picks out water by the surface colour `3f74ad`. Keep that exact colour as the main water fill, or update the shader.
- **Chimney smoke** is placed per level in `_set_house_look` and `_add_building`. Update those positions if chimneys move.

## Milestones
1. **Palette and style tile:** the new palette and a one-scene style sample, approved against the current art.
2. **Ground:** terrain blocks, path and water edges, fields, and the engine changes for edge tiles.
3. **Homes:** huts, cottages and townhouses as one family, with their night windows.
4. **Workplaces:** storehouse, windmill and sails, bakery, fisher, well, farm, woodcutter, sawmill, quarry and market.
5. **Nature and props:** trees, bushes, rocks and all props in true iso.
6. **People:** villagers in 4 iso facings, all outfits, the engine change for facings, and carried goods.
7. **Icons and UI:** goods and build icons, UI icons and the 9-slice panel.
8. **Polish pass:** a greyscale and silhouette review of the whole screen, a day and night comparison, then a README update, a commit and an artifact update.

## Constraints
- Everything original, drawn in Pixelwright. Asset packs may be studied for technique only: no tracing, no copied layouts.
- Pixel-perfect: no anti-aliasing on outer edges, no mixed pixel scales, nearest-neighbour filtering.
- The game must keep working after every milestone: same anchor points, a passing economy test, and a working web build.

## Sources
- Isometric lines and lighting: [Slynyrd Pixelblog 4: Graphical Projection Part 2](https://www.slynyrd.com/blog/2018/4/12/pixelblog-4-graphical-projection-part-2), [Slynyrd Pixelblog 41: Isometric Pixel Art](https://www.slynyrd.com/blog/2022/11/28/pixelblog-41-isometric-pixel-art), [Slynyrd Pixelblog 3: Graphical Projection Part 1](https://www.slynyrd.com/blog/2018/3/14/pixelblog-3-graphical-projections-1), [Tuts+ isometric pixel art house](https://design.tutsplus.com/tutorials/create-an-isometric-pixel-art-house-in-adobe-photoshop--cms-22088), [Tuts+ isometric farm](https://design.tutsplus.com/tutorials/how-to-create-a-sepia-kansas-farm-in-isometric-pixel-art-with-adobe-photoshop--cms-24958)
- Outlines and anti-aliasing: [Lospec: pixel art outlines](https://lospec.com/articles/pixel-art-outlines), [Lospec: outlines part 2, using colour](https://lospec.com/articles/pixel-art-outlines-part-2-using-color), [Pixel Parmesan: anti-aliasing fundamentals](https://pixelparmesan.com/anti-aliasing-fundamentals-for-pixel-artists), [Wesnoth: how to anti-alias sprite art](https://wiki.wesnoth.org/How_to_anti-alias_sprite_art)
- Common mistakes (pillow shading, banding, jaggies): [TU Delft study of pixel art errors](https://repository.tudelft.nl/file/File_65d43acd-9779-4eab-999b-9bcd4f0a96a9), [Pixel Grimoire: how to start making pixel art](https://medium.com/pixel-grimoire/how-to-start-making-pixel-art-4-f57f51dcfa02), [Android Arts pixel art tutorial](https://www.androidarts.com/pixtut/pixelart.htm)
- Colour ramps and hue shifting: [GameDev.net: Color Palettes](https://www.gamedev.net/articles/visual-arts/color-palettes-r4964/), [LPC: insights about colour ramps](https://lpc.opengameart.org/node/20643), [Lospec medieval palettes](https://lospec.com/palette-list/tag/medieval), [Lospec earthy palettes](https://lospec.com/palette-list/tag/earthy)
- Icons: [Slynyrd Pixelblog 24: Items](https://www.slynyrd.com/blog/2019/12/21/pixelblog-24-items), [Photon Storm 16×16 tutorial](https://photonstorm.com/art/tutorials-art/16x16-pixel-art-tutorial)
- Readability and value: [Reducing visual confusion in your game](https://icewyrmgames.github.io/research/reducing-visual-confusion-in-your-game), [Bugnet: pixel art that reads clearly](https://bugnet.io/blog/how-to-make-pixel-art-that-reads-clearly)
- Medieval buildings: [Herefordshire Through Time: how village houses were built](https://htt.herefordshire.gov.uk/herefordshires-past/the-medieval-period/villages/how-were-village-houses-constructed), [Peasant homes in medieval England](https://www.wikipedia.com/wiki/Peasant_homes_in_medieval_England), [Wealden hall house](https://wikiwand.com/en/Wealden_hall_house), [Building History: vernacular styles](https://www.buildinghistory.org/style/vernacular.shtml)
- 2.5D pixel strategy art direction: [Game Rant interview on Songs of Conquest's art](https://gamerant.com/songs-of-conquest-interview-carl-toftfelt-history-early-access-development/), [80.lv: mixing 2D billboards and 3D environments](https://80.lv/articles/mixing-2d-billboards-and-3d-environments-in-a-game/)
