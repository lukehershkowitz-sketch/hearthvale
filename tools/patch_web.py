"""Post-process the Godot web export so it can be hosted where .pck files are not served.

Embeds index.pck as base64 in index.pck.js and makes the loader read it from there.
Also sets the page title and description. Run after exporting the "Web" preset.
"""
import base64, pathlib, re, sys

web = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/web")
pck = web / "index.pck"
data = base64.b64encode(pck.read_bytes()).decode()
(web / "index.pck.js").write_text(f'window.HEARTHVALE_PCK="{data}";\n')
pck.unlink()

html = (web / "index.html").read_text()
html = re.sub(r"<title>.*?</title>", (
    "<title>Hearthvale</title>\n\t\t<meta name=\"claude:search\" content=\"Hearthvale is a cozy isometric "
    "pixel-art village builder made in Godot. Lay dirt roads, place thatched huts beside them and watch "
    "villagers move in and pay taxes. A relaxed medieval city-building sandbox in the spirit of classic town builders.\">"),
    html, count=1)
hook = """setStatusMode('progress');
		{
			const raw = atob(window.HEARTHVALE_PCK);
			const pckBytes = new Uint8Array(raw.length);
			for (let i = 0; i < raw.length; i++) pckBytes[i] = raw.charCodeAt(i);
			const basePreload = engine.preloadFile.bind(engine);
			engine.preloadFile = (file, path) => (file === 'index.pck' ? basePreload(pckBytes.buffer, 'index.pck') : basePreload(file, path));
		}
		engine.startGame({"""
assert "setStatusMode('progress');\n\t\tengine.startGame({" in html
html = html.replace("setStatusMode('progress');\n\t\tengine.startGame({", hook, 1)
html = html.replace('<script src="index.js"></script>', '<script src="index.pck.js"></script>\n\t\t<script src="index.js"></script>', 1)
assert "index.pck.js" in html
(web / "index.html").write_text(html)
print("patched", web)
