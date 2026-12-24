"""Optional Python maintenance helper for appearance_source.
Keep the runtime folders volume, www and examples next to ui.R.
"""
from pathlib import Path
import json
HERE=Path(__file__).resolve().parent
APP=HERE.parent
ui_path=APP/'ui.R'; ui=ui_path.read_text(encoding='utf-8')
header=(HERE/'header.html').read_text(encoding='utf-8').replace('__KRIGALITH_LOGO__',(HERE/'logo.svg').read_text(encoding='utf-8'))
start_marker='  # BEGIN KRIGALITH MAIN HEADER\n'; end_marker='  # END KRIGALITH MAIN HEADER\n'
block=start_marker+'  HTML('+json.dumps(header,ensure_ascii=False)+'),\n'+end_marker
if start_marker in ui:
 start=ui.index(start_marker);end=ui.index(end_marker,start)+len(end_marker)
 ui=ui[:start]+block+ui[end:]
else:
 previous='  titlePanel("GeoDataScience: An interactive tool for Variogram and Kriging"),\n'
 assert ui.count(previous)==1
 ui=ui.replace(previous,block,1)
head_start='    # BEGIN KRIGALITH APPEARANCE\n';head_end='    # END KRIGALITH APPEARANCE\n'
appearance=head_start+'    tags$style(HTML('+json.dumps((HERE/'appearance.css').read_text(encoding='utf-8'))+')),\n'
appearance+='    tags$script(HTML('+json.dumps((HERE/'appearance.js').read_text(encoding='utf-8'))+')),\n'+head_end
if head_start in ui:
 start=ui.index(head_start);end=ui.index(head_end,start)+len(head_end)
 ui=ui[:start]+appearance+ui[end:]
else:
 marker='    # END KRIGALITH APP CONTROLS\n'
 assert ui.count(marker)==1
 ui=ui.replace(marker,marker+appearance,1)
ui_path.write_text(ui,encoding='utf-8')
global_path=APP/'global.R'; code=global_path.read_text(encoding='utf-8')
begin='# BEGIN KRIGALITH APPEARANCE HELPERS\n';end='# END KRIGALITH APPEARANCE HELPERS\n'
helpers=begin+(HERE/'plot_theme.R').read_text(encoding='utf-8')+end
if begin in code:
 start=code.index(begin);stop=code.index(end,start)+len(end)
 code=code[:start]+helpers+code[stop:]
else:
 marker='# === Cancellable per-session analysis jobs ===\n'
 assert code.count(marker)==1
 code=code.replace(marker,helpers+'\n'+marker,1)
global_path.write_text(code,encoding='utf-8')
print('Updated main header, appearance CSS/JS and plot presentation helpers.')
