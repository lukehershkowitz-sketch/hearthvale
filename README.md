# Hearthvale

A cozy medieval pixel-art village builder made with Godot 4.8. The design is in `city-builder-prompt.md`.

## Milestone 1 (done)
- 48×48 isometric valley (64×32 tiles) with lakes and forests
- Camera: right/middle-drag or WASD/arrows to pan, mouse wheel or +/− to zoom (1×–4×, pixel-perfect)
- Tools: 1 Pan · 2 Road (drag to paint) · 3 Hut (must touch a road) · 4 Clear
- Villagers move into connected huts and pay taxes

## Build
```bash
godot --headless --import
godot --headless --export-release "Web" build/web/index.html
godot --headless --export-release "Linux" build/linux/Hearthvale.x86_64
godot --headless --export-release "Windows" build/windows/Hearthvale.exe
godot --headless --export-release "macOS" build/macos/Hearthvale.zip
```
Art is drawn in Pixelwright (project "Hearthvale") and exported to `assets/art/`.
