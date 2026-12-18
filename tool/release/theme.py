"""Draw installer background at both Finder scales."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import math
W,H=1440,940
im=Image.new("RGB",(W,H),"#f7f6ff")
draw=ImageDraw.Draw(im)
for x,y,r,hue in [(50,0,390,'#acfeec'),(1480,80,610,'#baaaff'),(1150,880,340,'#c1e3ff'),(30,860,400,'#e3caff')]:
    draw.ellipse((x-r,y-r,x+r,y+r),fill=hue)
im=im.filter(ImageFilter.GaussianBlur(198))
draw=ImageDraw.Draw(im,'RGBA')
def title(y,text,size,weight=0,color='#1c1a42'):
    font=ImageFont.truetype('/System/Library/Fonts/HelveticaNeue.ttc',size,index=weight)
    draw.text((720,y),text,font=font,anchor='mm',fill=color)
for j in range(18):
    points=[]
    for x in range(0,W+3,3):
        y=840+85*math.sin(x/250+j*.04)+j*8-0.06*x
        points.append((x,y))
    draw.line(points,fill=(255,255,255,135),width=2)
title(101,'Driftboard',82,1)
title(196,'Drag Driftboard to Applications to install.',36,0,'#484365')
for x in [350,1090]:
    draw.rounded_rectangle((x-193,293,x+193,708),radius=78,fill=(255,255,255,116),outline=(255,255,255,226),width=3)
for i in range(3):
    x=643+59*i
    draw.line([(x,433),(x+39,472),(x,511)],fill=(79,53,180,76+83*i),width=16,joint='curve')
title(855,'macOS   /   Apple silicon + Intel',26,0,'#484365')
im.save('build/drift@2x.png')
im.resize((720,470),Image.Resampling.LANCZOS).save('build/drift.png')
