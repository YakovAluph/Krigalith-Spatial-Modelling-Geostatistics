"""Optional maintenance helper. Run with Python 3 after editing intro.*.

Reuses the embedded assets already in ui.R. Python is not needed to run or
deploy the Shiny app. No source folder or asset folder is loaded at runtime.
"""
from pathlib import Path
import json
import re

HERE = Path(__file__).resolve().parent
UI = HERE.parent / "ui.R"
text = UI.read_text(encoding="utf-8")
decoder = json.JSONDecoder()


def literal_after(marker):
    start = text.rindex(marker) + len(marker)
    value, length = decoder.raw_decode(text[start:])
    return start, start + length, value


style = literal_after("tags$style(HTML(")
script = literal_after("tags$script(HTML(")
markup = literal_after("  HTML(")
fonts = re.findall(r"data:font/ttf;base64,[A-Za-z0-9+/=]+", style[2])
day = re.search(r"data:image/jpeg;base64,[A-Za-z0-9+/=]+", style[2])
night = re.search(r"data:image/png;base64,[A-Za-z0-9+/=]+", script[2])
if len(fonts) != 2 or day is None or night is None:
    raise SystemExit("The expected embedded assets were not found. Keep a backup of ui.R.")
assets = dict(zip(("__FONT_400__", "__FONT_600__"), fonts))
assets.update({"__EARTH_DAY__": day.group(), "__EARTH_NIGHT__": night.group()})
replacements = []
for literal, filename in ((style, "intro.css"), (script, "intro.js"), (markup, "intro.html")):
    value = (HERE / filename).read_text(encoding="utf-8")
    for placeholder, asset in assets.items():
        value = value.replace(placeholder, asset)
    if re.search(r"__(?:EARTH|FONT)_", value):
        raise SystemExit(f"Unresolved asset placeholder in {filename}")
    replacements.append((literal[0], literal[1], json.dumps(value, ensure_ascii=False)))
for start, end, value in sorted(replacements, reverse=True):
    text = text[:start] + value + text[end:]
UI.write_text(text, encoding="utf-8")
print("Updated ui.R. Restart the Shiny app to load your title-screen edits.")
