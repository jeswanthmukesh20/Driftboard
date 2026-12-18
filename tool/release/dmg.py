import os
app=os.path.abspath('build/macos/Build/Products/Release/driftboard.app')
files=[(app,'Driftboard.app')]
symlinks={'Applications':'/Applications'}
icon_locations={'Driftboard.app':(175,235),'Applications':(545,235)}
background=os.path.abspath('build/drift.png')
icon=os.path.join(app,'Contents/Resources/AppIcon.icns')
window_rect=((160,140),(720,470))
icon_size=112
text_size=14
show_toolbar=False
show_status_bar=False
show_tab_view=False
show_pathbar=False
show_sidebar=False
default_view='icon-view'
format='UDZO'
