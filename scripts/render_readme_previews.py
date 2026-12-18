#!/usr/bin/env python3
"""Render reproducible README illustrations from the actual Lua view functions.
Optional docs-only dependencies: Lua (or texlua), Pillow and DejaVu Sans Mono.
Run from any directory: python3 scripts/render_readme_previews.py
"""
import os
import pathlib
import shutil
import subprocess
from collections import defaultdict
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "previews"
OUT.mkdir(parents=True, exist_ok=True)
runner = shutil.which("lua") or shutil.which("texlua") or shutil.which("luajit")
if not runner:
    raise SystemExit("Install Lua or texlua to regenerate the previews.")
data = subprocess.check_output([runner, "scripts/readme_preview_fixture.lua"], cwd=ROOT,
                               env={**os.environ, "TZ": "UTC"}, text=True)
ROWS = defaultdict(list)
for line in data.splitlines():
    name, group, start, end, segment, value = line.split("\t", 5)
    ROWS[name].append((group, start, end, segment, value))

BG="#1e2030"; PANE="#24283b"; ACTIVE="#292e42"; LINE="#393e53"; TEXT="#c0caf5"
BLUE="#7aa2f7"; CYAN="#7dcfff"; GREEN="#9ece6a"; GOLD="#e0af68"; PURPLE="#bb9af7"; RED="#f7768e"; MUTED="#7982a8"
COLORS={"ClaudeUsageHeading":BLUE,"ClaudeUsageMuted":MUTED,"ClaudeUsageNormal":GREEN,
        "ClaudeUsageWarning":GOLD,"ClaudeUsageCritical":RED}
FONT = os.environ.get("PREVIEW_FONT","DejaVuSansMono.ttf")
BOLD = os.environ.get("PREVIEW_BOLD_FONT","DejaVuSansMono-Bold.ttf")
def font(size, strong=False):
    return ImageFont.truetype(BOLD if strong else FONT, size)
F=font(15); FB=font(15,True); SMALL=font(13); FS=font(14)
CW=F.getlength("M"); LH=21

def box(d,rect,fill,outline=None,width=1,r=0):
    if r: d.rounded_rectangle(rect,r,fill=fill,outline=outline,width=width)
    else: d.rectangle(rect,fill=fill,outline=outline,width=width)

def text(d,x,y,s,c=TEXT,f=F):
    d.text((x,y),s,font=f,fill=c,anchor="lt")

def right(d,x,y,s,c=TEXT,f=F):
    d.text((x,y),s,font=f,fill=c,anchor="rt")

def rule(d,x0,y,x1):
    d.line((x0,y,x1,y),fill=LINE,width=1)

def rows(d, key, x, y):
    for i,(group,start,end,seg,value) in enumerate(ROWS[key]):
        pos=y+i*LH
        c=COLORS.get(group,TEXT)
        f=FB if group=="ClaudeUsageHeading" else F
        if start and end:
            raw=value.encode()
            a=raw[:int(start)].decode(); b=raw[int(start):int(end)].decode(); coda=raw[int(end):].decode()
            text(d,x,pos,a,c,f)
            text(d,x+F.getlength(a),pos,b,COLORS.get(seg,MUTED),f)
            text(d,x+F.getlength(a+b),pos,coda,c,f)
        else:
            text(d,x,pos,value,c,f)

def window(w,h,title):
    im=Image.new("RGB",(w,h),BG)
    d=ImageDraw.Draw(im)
    box(d,(0,0,w-1,h-1),BG,LINE,1,10)
    box(d,(1,1,w-2,35),ACTIVE)
    for i,c in enumerate((RED,GOLD,GREEN)):
        d.ellipse((14+i*17,12,24+i*17,22),fill=c)
    d.text((w//2,18),title,font=FS,fill=TEXT,anchor="mm")
    return im,d

def status(d,w,h,with_usage=True):
    y=h-30
    box(d,(1,y,w-2,h-2),ACTIVE)
    box(d,(1,y,85,h-2),BLUE)
    text(d,12,y+6,"NORMAL",BG,FB)
    text(d,99,y+7,"main  init.lua",TEXT,FS)
    if with_usage:
        right(d,w-130,y+7,"Claude 5h 42% | 7d 18%",GREEN,FS)
    right(d,w-13,y+7,"94%  18:4",TEXT,FS)

def save(im,name):
    im.save(OUT/(name+".png"),optimize=True)

def explorer(d,x0,x1,y0,y1):
    box(d,(x0,y0,x1,y1),PANE)
    text(d,x0+12,y0+9,"Explorer",GOLD,FB)
    rule(d,x0+10,y0+32,x1-10)
    items=[("claude-usage.nvim",CYAN),("  lua/",BLUE),("    claude-usage/",BLUE),
           ("      init.lua",TEXT),("      dashboard.lua",TEXT),("      layout.lua",TEXT),
           ("  plugin/",BLUE),("  scripts/",BLUE),("  tests/",BLUE),("  README.md",TEXT),("  LICENSE",TEXT)]
    for i,(label,c) in enumerate(items):
        yy=y0+43+i*LH
        if yy+LH>y1: break
        if "init.lua" in label: box(d,(x0+2,yy-3,x1-2,yy+17),ACTIVE)
        text(d,x0+12,yy,label,c,SMALL)

CODE=[
 ("return {",PURPLE),('  {',TEXT),('    "IKHINtech/claude-usage.nvim",',GREEN),
 ('    main = "claude-usage",',GREEN),('    opts = {',BLUE),('      refresh_interval = 30,',TEXT),
 ('      dashboard = {',BLUE),('        style = "MODE",',GREEN),('        compact = "auto",',GREEN),
 ('        sidebar_width = 36,',TEXT),('        integrated_height = 16,',TEXT),
 ('      },',TEXT),('    },',TEXT),('  },',TEXT),('}',TEXT)]
def editor(d,x0,x1,y0,y1,mode,code=True):
    box(d,(x0,y0,x1,y1),BG)
    box(d,(x0,y0,x1,y0+29),ACTIVE)
    text(d,x0+14,y0+8,"claude-usage.lua",CYAN,FS)
    if not code:return
    for i,(s,c) in enumerate(CODE,1):
        yy=y0+39+(i-1)*LH
        if yy+LH>y1:break
        right(d,x0+30,yy,str(i),MUTED,SMALL)
        text(d,x0+42,yy,s.replace("MODE",mode),c,SMALL)

# Layout illustrations use exact renderer output inside an illustrative editor frame.
for mode in ("float","sidebar","integrated"):
    w=1260; h=780
    im,d=window(w,h,"Neovim · LazyVim")
    left=345 if mode=="integrated" else 228
    top=36; bottom=h-31
    if mode=="integrated":
        divider=top+330
        explorer(d,1,left,top,divider)
        editor(d,left+1,w-2,top,bottom,mode)
        box(d,(1,divider+1,left,bottom),PANE,LINE)
        rows(d,"integrated",10,divider+10)
    elif mode=="sidebar":
        side=360
        explorer(d,1,left,top,bottom)
        editor(d,left+1,w-side-1,top,bottom,mode)
        box(d,(w-side,top,w-2,bottom),PANE,LINE)
        rows(d,"sidebar",w-side+13,top+13)
    else:
        explorer(d,1,left,top,bottom)
        editor(d,left+1,w-2,top,bottom,mode)
        pw=500; ph=len(ROWS["float"])*LH+40; x=(w-pw)//2+64; y=(top+bottom-ph)//2
        box(d,(x+8,y+8,x+pw+8,y+ph+8),"#151722",r=10)
        box(d,(x,y,x+pw,y+ph),PANE,BLUE,2,9)
        box(d,(x+pw//2-72,y-2,x+pw//2+72,y+12),PANE)
        text(d,x+pw//2-65,y-3,"Claude Usage",BLUE,FB)
        rows(d,"float",x+14,y+23)
    status(d,w,h)
    save(im,mode)

# Each detail preview is a full panel including every row, rather than a crop.
for key in ("hourly","weekly","models","projects","agents","forecast","profiles","room","room_compact"):
    width=58 if key!="room_compact" else 36
    w=max(410,int(width*CW)+36); h=36+len(ROWS[key])*LH+37
    im,d=window(w,h,"Claude Usage · "+key.replace("_"," ").title())
    box(d,(1,36,w-2,h-31),PANE)
    rows(d,key,17,46)
    # At this width real compact Lualine intentionally hides the component.
    box(d,(1,h-28,w-2,h-2),ACTIVE)
    text(d,12,h-23,"NORMAL",BLUE,FS)
    right(d,w-13,h-23,"claude-usage",MUTED,FS)
    save(im,key)

# Menu illustrates vim.ui.select using a conventional list; the actual UI is supplied by the user's select provider.
w,h=850,387
im,d=window(w,h,"Claude Usage · Navigation")
box(d,(1,36,w-2,h-31),PANE)
box(d,(222,48,627,331),BG,BLUE,1,7)
text(d,239,63,"Claude Usage",BLUE,FB)
rule(d,239,88,610)
for i,label in enumerate(("Usage","Hourly","Weekly","Models","Projects","Agents","Forecast","Profiles","Orbit Room")):
    y=101+i*24
    if i==2: box(d,(232,y-4,617,y+19),ACTIVE)
    text(d,245,y,("> " if i==2 else "  ")+label,CYAN if i==2 else TEXT,FS)
text(d,15,h-22,"Select provider example · m / Enter",MUTED,SMALL)
save(im,"menu")

w,h=1100,110
im,d=window(w,h,"Neovim · Lualine")
text(d,14,50,"lua/plugins/claude-usage.lua",MUTED,FS)
status(d,w,h)
save(im,"lualine")
print(f"Rendered {len(list(OUT.glob('*.png')))} PNG previews in {OUT}")
