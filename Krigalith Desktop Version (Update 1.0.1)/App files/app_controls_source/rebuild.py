"""Optional Python maintenance helper for app_controls_source.
Keep the runtime folders volume, www and examples next to ui.R.
"""
from pathlib import Path
import json
HERE=Path(__file__).resolve().parent
APP=HERE.parent
global_path=APP/'global.R'
global_r=global_path.read_text(encoding='utf-8')
job_marker='# === Cancellable per-session analysis jobs ===\n'
map_marker='# === Full-screen Leaflet control (preserves the existing map instance) ===\n'
prefix=global_r.split(job_marker,1)[0]
assert job_marker in global_r and map_marker in global_r
global_r=prefix+job_marker+(HERE/'analysis_jobs.R').read_text(encoding='utf-8')+'\n'+map_marker
global_r+='gsAddMapFullscreen <- function(map) {\n  htmlwidgets::onRender(map, '+json.dumps((HERE/'map_fullscreen.js').read_text(encoding='utf-8'))+')\n}\n'
global_path.write_text(global_r,encoding='utf-8')
ui_path=APP/'ui.R';ui=ui_path.read_text(encoding='utf-8')
begin='    # BEGIN KRIGALITH APP CONTROLS\n';end='    # END KRIGALITH APP CONTROLS\n'
start=ui.index(begin);stop=ui.index(end,start)+len(end)
controls=begin
controls+='    tags$style(HTML('+json.dumps((HERE/'controls.css').read_text(encoding='utf-8'))+')),\n'
controls+='    tags$script(HTML('+json.dumps((HERE/'controls.js').read_text(encoding='utf-8'))+')),\n'
controls+=end
ui_path.write_text(ui[:start]+controls+ui[stop:],encoding='utf-8')
print('Updated global.R and ui.R. Restart the app to load control edits.')
