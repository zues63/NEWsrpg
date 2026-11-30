"""Original Grey Crown assets. Python 3.11+, Pillow, NumPy; no downloaded media.
Rebuild EVERYTHING: python scripts/generate_assets.py --all
Visual target only: python scripts/generate_assets.py --preview
Raster/audio only: python scripts/generate_assets.py
All coordinates are hand-authored pixel clusters, with deterministic seeded synthesis.
"""
from __future__ import annotations
import argparse, hashlib, json, math, subprocess, wave
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'assets'
TESTS = ROOT / 'tests'
SR = 32000
O = '#111c2c'
INK = '#28394b'
SILVER = '#8ca9a3'
GOLD = '#d4b079'
RUST = '#d5714d'
IVORY = '#ede2c8'
PALE = '#f5ecd7'
STATES = ['idle', 'walk', 'attack', 'cast', 'hit', 'down']
DIRS = ['north', 'east', 'south', 'west']
# id, class, coat, hair, hairstyle, skin, personal identifying feature
PEOPLE = [
 ('shen','swordsman','#a64e3e','#344052','swept','#d7a783','scarf'),
 ('lu','knight','#516779','#322e38','short','#cfa380','scar'),
 ('tang','archer','#577754','#603d36','braid','#dfae87','leaf'),
 ('wen','cleric','#d4c5a0','#504449','long','#d3a084','lamp'),
 ('chi','mage','#68648b','#243241','bun','#dbb28e','glasses'),
 ('ruan','rogue','#497b79','#382f39','spiky','#bb8e76','mask'),
 ('su','knight','#7c7660','#313340','part','#c8a18c','beard'),
 ('ye','archer','#42777e','#2d3943','pony','#c2947b','band'),
 ('pei','knight','#875b50','#7c8383','short','#bb947e','beard'),
 ('qi','oath','#81708d','#b7b4a4','long','#cbb29a','crown'),
]
CLASS_STYLE = [
 ('swordsman','#a75e46','swept','scarf'),('knight','#62748a','helmet','visor'),
 ('archer','#587851','hood','leaf'),('mage','#6c638b','hat','orb'),
 ('cleric','#c6bc9d','hood','lamp'),('rogue','#447976','hood','mask'),
 ('oath','#83748b','helmet','crown'),('star','#4d718b','long','star'),
]
NPCS = [
 ('captain','knight','#8a643e','#302b35','short','#bc9176','band'),
 ('civilian','civilian','#9a896b','#51443c','hood','#cba386','none'),
]
PORTRAIT_PEOPLE = PEOPLE + [NPCS[0]]
ALL = PEOPLE + [(c,c,col,'#38414a',hair,'#cba17f',feature) for c,col,hair,feature in CLASS_STYLE] + NPCS
SFX = 'cursor confirm cancel menu stepGrass stepStone stepWater sword arrow fire water wind earth light dark heal critical dodge down level card persuadeOk persuadeNo victory defeat shield revive rain snow bell page coin'.split()

def rgb(c):
    return tuple(bytes.fromhex(c.lstrip('#'))) if isinstance(c,str) else c[:3]
def shade(c, factor):
    return tuple(int(max(0,min(255,x*factor))) for x in rgb(c))
def poly(d, pts, fill, outline=O):
    d.polygon(pts, fill=fill)
    if outline: d.line(pts+[pts[0]],fill=outline,width=1)
def line(d, pts, fill, width=1): d.line(pts,fill=fill,width=width)
def rect(d, box, fill, outline=None): d.rectangle(box,fill=fill,outline=outline)


def sprite(desc, facing, state, frame):
    ident, job, coat, hair, style, skin, feature = desc
    im = Image.new('RGBA',(32,48))
    d = ImageDraw.Draw(im)
    side = facing in (1,3)
    back = facing == 0
    # All poses share the baseline 44 and an explicit bottom-centre anchor.
    walk = [0,-1,0,1][frame] if state == 'walk' else 0
    bob = [0,-1,0,0][frame] if state in ('idle','walk') else 0
    lean = [0,-2,2,1][frame] if state == 'attack' else ([0,-2,-1,1][frame] if state == 'hit' else 0)
    lift = [0,1,3,1][frame] if state == 'cast' else 0
    cx, hy = 15+lean, 10+bob
    clothdark, clothlight = shade(coat,.67), shade(coat,1.27)
    hairlight, skindark = shade(hair,1.4), shade(skin,.76)
    heavy = job in ('knight','oath')
    robe = job in ('mage','cleric')
    # Cape behind body: stepped contour, folds, clasp and individual hem shapes.
    cape_w = 9 if heavy else 7
    poly(d,[(cx-6,hy+10),(cx+6,hy+10),(cx+cape_w,38+bob),(cx+4,40+bob),
            (cx,38+bob),(cx-cape_w,39+bob)],clothdark)
    line(d,[(cx-5,hy+14),(cx-6,35+bob)],coat)
    line(d,[(cx+4,hy+14),(cx+6,36+bob)],shade(coat,.83))
    # Boots / trousers articulate opposite strides; separate heel and toe clusters.
    for leg in (-1,1):
        lx = cx + leg*4
        stride = walk*leg*2
        poly(d,[(lx-2,33+bob),(lx+2,33+bob),(lx+2+stride,40),
                (lx+3+stride,43),(lx-3+stride,43),(lx-3,40)],INK)
        line(d,[(lx-1,35+bob),(lx-1+stride,39)],SILVER if heavy else shade(coat,.81))
        rect(d,(lx-2+stride,40,lx+1+stride,41),GOLD if heavy else '#795949')
        rect(d,(lx-2+stride,43,lx+2+stride,43),O)
    # Tunic silhouette / armour breastplate, with narrow sleeves and an actual waist.
    tw=5 if side else (7 if heavy else 6)
    poly(d,[(cx-tw,hy+11),(cx+tw,hy+11),(cx+tw+1,hy+17),
            (cx+4,hy+23),(cx+6,hy+28),(cx-6,hy+28),(cx-4,hy+22),
            (cx-tw-1,hy+17)],coat)
    poly(d,[(cx-tw+1,hy+12),(cx-1,hy+13),(cx-2,hy+22),(cx-4,hy+26),(cx-tw+1,hy+26)],clothlight,None)
    line(d,[(cx+3,hy+14),(cx+2,hy+23),(cx+4,hy+26)],clothdark)
    if heavy:
        poly(d,[(cx-5,hy+12),(cx,hy+14),(cx+5,hy+12),(cx+4,hy+20),(cx,hy+22),(cx-4,hy+20)],SILVER)
        line(d,[(cx-4,hy+13),(cx-3,hy+18),(cx,hy+20)],IVORY)
        line(d,[(cx,hy+15),(cx,hy+20)],'#5e7c81')
        for sx in (-1,1):
            poly(d,[(cx+sx*5,hy+10),(cx+sx*9,hy+12),(cx+sx*8,hy+16),(cx+sx*4,hy+14)],shade(SILVER,.9))
            line(d,[(cx+sx*5,hy+11),(cx+sx*8,hy+12)],IVORY)
    if robe:
        poly(d,[(cx-4,hy+19),(cx+4,hy+19),(cx+8,41),(cx+3,42),(cx-1,40),(cx-7,42)],coat)
        line(d,[(cx,hy+19),(cx,39)],GOLD)
        line(d,[(cx-4,hy+23),(cx-5,39)],clothlight)
        line(d,[(cx+4,hy+23),(cx+6,40)],clothdark)
        line(d,[(cx-5,40),(cx-1,38),(cx+3,40),(cx+6,39)],GOLD)
    if back:
        poly(d,[(cx-5,hy+11),(cx+5,hy+11),(cx+7,36+bob),(cx+1,38+bob),(cx-6,36+bob)],coat)
        line(d,[(cx-3,hy+14),(cx-4,34+bob)],clothlight)
        line(d,[(cx+3,hy+15),(cx+4,34+bob)],clothdark)
    else:
        line(d,[(cx-5,hy+22),(cx+5,hy+22)],'#5a4135',2)
        rect(d,(cx-1,hy+21,cx+1,hy+23),GOLD)
        line(d,[(cx-4,hy+12),(cx+3,hy+23)],'#735544',2)
    # Head: ears, jaw, temples, directional facial plane and hair clusters.
    headw=4 if side else 5
    poly(d,[(cx-headw+1,hy),(cx+headw-1,hy),(cx+headw+1,hy+3),
            (cx+headw,hy+8),(cx+2,hy+11),(cx-2,hy+11),
            (cx-headw,hy+8),(cx-headw-1,hy+3)],skin)
    if not back:
        rect(d,(cx+headw,hy+4,cx+headw+1,hy+6),skindark)
        line(d,[(cx+3,hy+7),(cx+2,hy+9),(cx,hy+10)],skindark)
        if side:
            rect(d,(cx+2,hy+4,cx+3,hy+5),O)
            rect(d,(cx+5,hy+6,cx+6,hy+7),skin)
            line(d,[(cx+2,hy+9),(cx+4,hy+9)],'#875f55')
        else:
            rect(d,(cx-3,hy+5,cx-2,hy+5),O); rect(d,(cx+2,hy+5,cx+3,hy+5),O)
            rect(d,(cx-2,hy+4,cx-2,hy+4),PALE)
            rect(d,(cx,hy+7,cx+1,hy+7),skindark)
            line(d,[(cx-1,hy+9),(cx+1,hy+9)],'#875f55')
    hairpoly=[(cx-6,hy+4),(cx-6,hy),(cx-3,hy-3),(cx+2,hy-3),
              (cx+6,hy),(cx+5,hy+4),(cx+2,hy+1),(cx,hy+3),(cx-2,hy+1),(cx-4,hy+5)]
    poly(d,hairpoly,hair)
    line(d,[(cx-4,hy),(cx-2,hy-1),(cx+1,hy-1)],hairlight)
    if back:
        poly(d,[(cx-5,hy+1),(cx+5,hy+1),(cx+5,hy+7),(cx+2,hy+10),(cx-3,hy+9),(cx-5,hy+6)],hair)
        line(d,[(cx-3,hy+1),(cx-3,hy+6),(cx-1,hy+8)],hairlight)
    if style in ('long','braid','pony'):
        px = cx-4 if side else cx+4
        if style=='long':
            poly(d,[(cx-5,hy+1),(cx-4,hy+13),(cx-6,hy+16),(cx-7,hy+10)],hair)
            poly(d,[(cx+4,hy+2),(cx+7,hy+11),(cx+5,hy+16),(cx+3,hy+11)],hair)
            line(d,[(cx+5,hy+7),(cx+5,hy+12)],hairlight)
        else:
            for q in range(5):
                xx=px+((q+frame)%2 if state=='walk' else q%2)
                rect(d,(xx-1,hy+8+q*2,xx+1,hy+10+q*2),hair)
                rect(d,(xx-1,hy+8+q*2,xx,hy+8+q*2),hairlight)
            rect(d,(px,hy+18,px+2,hy+19),RUST)
    if style=='bun':
        d.ellipse((cx-4,hy-6,cx+2,hy),fill=hair,outline=O)
        line(d,[(cx-4,hy-3),(cx+3,hy-3)],GOLD)
    if style=='spiky':
        poly(d,[(cx-6,hy),(cx-7,hy-4),(cx-3,hy-2),(cx,hy-6),(cx+2,hy-2),(cx+5,hy-4),(cx+5,hy+2)],hair)
        line(d,[(cx-3,hy-1),(cx,hy-3)],hairlight)
    if style in ('hood','hat'):
        poly(d,[(cx-7,hy+9),(cx-7,hy),(cx-2,hy-4),(cx+4,hy-3),(cx+7,hy+2),(cx+6,hy+10),
                (cx+4,hy+8),(cx+4,hy+1),(cx-3,hy),(cx-4,hy+8)],clothdark)
        line(d,[(cx-6,hy+2),(cx-5,hy-1),(cx-2,hy-2),(cx+3,hy-1)],clothlight)
        if style=='hat':
            poly(d,[(cx-8,hy),(cx-4,hy-2),(cx-1,hy-9),(cx+2,hy-8),(cx+5,hy-1),(cx+8,hy+1)],coat)
            line(d,[(cx-4,hy-1),(cx+4,hy)],GOLD)
    if style=='helmet':
        poly(d,[(cx-6,hy+5),(cx-6,hy),(cx-3,hy-3),(cx+3,hy-3),(cx+6,hy),(cx+6,hy+6),
                (cx+3,hy+7),(cx+3,hy+2),(cx-3,hy+2),(cx-3,hy+7)],SILVER)
        line(d,[(cx-4,hy),(cx-2,hy-2),(cx+2,hy-2)],IVORY)
        if not back: line(d,[(cx-3,hy+4),(cx+3,hy+4)],O)
    if feature=='crown':
        poly(d,[(cx-5,hy),(cx-5,hy-4),(cx-2,hy-2),(cx,hy-5),(cx+2,hy-2),(cx+5,hy-4),(cx+5,hy)],GOLD)
        rect(d,(cx,hy-2,cx,hy-1),RUST)
    if feature=='scarf':
        line(d,[(cx-4,hy+11),(cx+4,hy+11)],RUST,2)
        poly(d,[(cx+3,hy+11),(cx+9,hy+13),(cx+8+frame%2,hy+21),(cx+5,hy+18)],RUST)
        line(d,[(cx+6,hy+13),(cx+7,hy+18)],GOLD)
    if feature=='leaf':
        poly(d,[(cx-5,hy+1),(cx-5,hy-5),(cx-2,hy-3)],SILVER)
    if feature=='band': line(d,[(cx-5,hy+2),(cx+5,hy+2)],RUST,2)
    if feature=='star':
        line(d,[(cx-2,hy),(cx+2,hy)],GOLD); line(d,[(cx,hy-2),(cx,hy+2)],GOLD)
    if not back:
        if feature=='mask': poly(d,[(cx-4,hy+6),(cx+4,hy+6),(cx+3,hy+10),(cx-2,hy+11)],coat)
        if feature=='glasses':
            d.rectangle((cx-4,hy+4,cx-1,hy+6),outline=GOLD); d.rectangle((cx+1,hy+4,cx+4,hy+6),outline=GOLD)
            rect(d,(cx,hy+5,cx,hy+5),GOLD)
        if feature=='scar': line(d,[(cx+3,hy+3),(cx+2,hy+7)],'#97645c')
        if feature=='beard':
            poly(d,[(cx-4,hy+7),(cx-2,hy+8),(cx,hy+7),(cx+3,hy+7),(cx+3,hy+10),(cx,hy+12),(cx-3,hy+10)],hair,None)
            rect(d,(cx-1,hy+8,cx+1,hy+8),skin)
    if state in ('idle','walk'):
        # A short weighted cloak ribbon follows a four-key breeze cycle, including
        # rear views; paired with breathing/stride this keeps all four keys distinct.
        sway=[-1,0,2,1][frame]
        poly(d,[(cx-5,hy+21),(cx-3,hy+22),(cx-4+sway,hy+28),
                (cx-6+sway,hy+30),(cx-6+sway,hy+26)],clothlight)
        line(d,[(cx-5,hy+23),(cx-5+sway,hy+27)],GOLD)
    # Hands and equipment, kept within frame at maximum attack extension.
    handx=cx+7; handy=hy+21
    if state=='attack': handx = [cx+6,cx+3,cx+11,cx+8][frame]; handy=[hy+21,hy+12,hy+16,hy+19][frame]
    if state=='cast': handx=cx+8; handy=hy+19-lift*2
    poly(d,[(cx+5,hy+13),(cx+8,hy+15),(handx+1,handy),(handx-2,handy+1),(cx+4,hy+17)],coat)
    rect(d,(handx-1,handy-1,handx+1,handy+1),skin,O)
    if heavy:
        poly(d,[(cx-10,hy+17),(cx-5,hy+15),(cx-2,hy+17),(cx-3,hy+26),(cx-6,hy+29),(cx-10,hy+25)],clothdark)
        line(d,[(cx-9,hy+18),(cx-6,hy+17),(cx-3,hy+18),(cx-4,hy+24),(cx-6,hy+27),(cx-9,hy+24),(cx-9,hy+18)],GOLD)
        line(d,[(cx-6,hy+19),(cx-6,hy+24)],IVORY)
    if job in ('swordsman','knight','oath','rogue'):
        length=7 if job=='rogue' else 12
        if state=='attack' and frame==2:
            ex=min(30,handx+6); ey=max(2,handy-6)
        elif state=='attack' and frame==1:
            ex=max(2,handx-9); ey=max(1,handy-9)
        else: ex=handx+2; ey=handy-length
        ex=max(1,min(30,ex))
        line(d,[(handx,handy),(ex,ey)],O,4)
        line(d,[(handx,handy-1),(ex,ey)],SILVER,2)
        line(d,[(handx,handy-2),(ex,ey)],IVORY)
        line(d,[(handx-3,handy-2),(handx+3,handy-1)],GOLD)
        rect(d,(handx,handy,handx,handy+2),'#715044')
    elif job in ('archer','star'):
        bx=min(26,handx+1)
        curve=[(bx-1,handy-11),(bx+3,handy-7),(bx+4,handy-2),(bx+3,handy+4),(bx-1,handy+8)]
        line(d,curve,O,3); line(d,curve,GOLD)
        line(d,[(bx-1,handy-11),(bx-(3 if state=='attack' and frame==1 else 0),handy-1),(bx-1,handy+8)],IVORY)
        if state=='attack':
            line(d,[(bx-7,handy-2),(min(30,bx+6),handy-2)],SILVER)
            poly(d,[(min(30,bx+6),handy-2),(min(28,bx+4),handy-4),(min(28,bx+4),handy)],IVORY,None)
        # Quiver tips project above shoulder, identifiable even from behind.
        line(d,[(cx-6,hy+14),(cx-8,hy+5)],'#795342',3)
        line(d,[(cx-8,hy+6),(cx-9,hy+3)],IVORY)
        line(d,[(cx-6,hy+7),(cx-7,hy+3)],IVORY)
    elif job in ('mage','cleric'):
        sx=min(28,handx+2)
        line(d,[(sx,hy+8),(sx-1,41)],O,3); line(d,[(sx,hy+8),(sx-1,40)],GOLD)
        if job=='cleric':
            poly(d,[(sx,hy+3),(sx+3,hy+7),(sx,hy+11),(sx-3,hy+7)],IVORY)
            rect(d,(sx-1,hy+5,sx+1,hy+8),GOLD)
        else:
            d.ellipse((sx-3,hy+3,sx+3,hy+9),fill=clothlight,outline=O)
            rect(d,(sx-1,hy+4,sx,hy+5),IVORY)
    if state=='cast':
        # Four distinct travelling sparks, no blurred anti-aliasing.
        for k in range(3):
            angle=(frame*1.4+k*2.1)
            xx=int(15+math.cos(angle)*12); yy=int(18+math.sin(angle)*12)
            line(d,[(xx-1,yy),(xx+1,yy)],GOLD); line(d,[(xx,yy-1),(xx,yy+1)],IVORY)
    if state=='hit':
        if frame in (1,2):
            line(d,[(4,16+frame),(7,18+frame)],RUST)
            line(d,[(25,10+frame),(28,8+frame)],IVORY)
    if facing==3: im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if state=='down':
        # Collapsed pose is a flattened, rotated body, with four readable fall stages.
        bbox=im.getbbox(); body=im.crop(bbox)
        angle=[28,58,86,90][frame]
        body=body.rotate(angle,resample=Image.Resampling.NEAREST,expand=True)
        body.thumbnail((29,35 if frame==0 else 24),Image.Resampling.NEAREST)
        im=Image.new('RGBA',(32,48)); im.alpha_composite(body,((32-body.width)//2,44-body.height))
    return im


def portrait(desc, emotion):
    ident,job,coat,hair,style,skin,feature=desc
    im=Image.new('RGBA',(48,48)); d=ImageDraw.Draw(im)
    # Painted at a true 48px grid and doubled nearest: hard clusters, no subpixels.
    cd,cl=shade(coat,.63),shade(coat,1.22)
    sh,hi=shade(skin,.76),shade(skin,1.13)
    # Angular shoulder silhouette, asymmetric cape and collar.
    poly(d,[(2,47),(4,38),(12,33),(17,32),(18,28),(30,28),(31,33),(39,36),(44,40),(46,47)],coat)
    poly(d,[(4,39),(13,35),(18,34),(15,42),(17,47),(3,47)],cl,None)
    poly(d,[(32,34),(39,37),(44,41),(45,47),(29,47),(31,40)],cd,None)
    poly(d,[(18,27),(29,27),(30,35),(24,39),(17,34)],skin)
    poly(d,[(25,28),(29,27),(30,34),(25,36),(20,34)],sh,None)
    if job in ('knight','oath'):
        poly(d,[(6,37),(13,34),(18,37),(16,43),(7,44),(3,41)],SILVER)
        line(d,[(6,38),(12,36),(16,38)],IVORY)
        poly(d,[(30,36),(35,34),(42,38),(44,42),(36,44),(30,41)],shade(SILVER,.8))
        line(d,[(34,36),(40,39)],SILVER)
    if job in ('cleric','mage'):
        poly(d,[(14,33),(18,31),(23,38),(21,46),(15,40)],IVORY if job=='cleric' else cl)
        poly(d,[(29,31),(33,34),(30,42),(24,46),(25,38)],GOLD)
        line(d,[(23,38),(22,47)],GOLD)
    else:
        line(d,[(13,35),(30,47)],'#795541',3)
        line(d,[(14,35),(31,47)],GOLD)
    # Ears / cheeks and tapered jaw.
    poly(d,[(13,18),(11,20),(12,26),(16,27),(18,31),(23,34),(28,32),(32,27),
            (35,25),(35,20),(32,18),(31,11),(27,7),(19,7),(14,12)],skin)
    poly(d,[(29,13),(32,18),(32,24),(30,28),(27,31),(23,32),(26,28),(28,22)],sh,None)
    poly(d,[(16,15),(20,11),(25,11),(26,15),(22,18),(16,18)],hi,None)
    line(d,[(13,21),(14,24)],sh); line(d,[(33,21),(32,24)],sh)
    # Brows/eyes are repositioned by expression, not merely recoloured.
    if emotion=='angry':
        line(d,[(16,19),(20,21)],hair,2); line(d,[(26,21),(30,19)],hair,2)
        line(d,[(16,22),(20,22)],O); line(d,[(26,22),(30,22)],O)
        rect(d,(18,22,19,23),O); rect(d,(27,22,28,23),O)
        line(d,[(20,29),(22,28),(26,28),(28,29)],'#78544e')
        line(d,[(23,18),(23,20)],sh)
    elif emotion=='sad':
        line(d,[(16,21),(20,19)],hair); line(d,[(26,19),(30,21)],hair)
        line(d,[(16,23),(19,24),(21,23)],O); line(d,[(26,23),(28,24),(30,23)],O)
        rect(d,(19,23,19,24),'#516978'); rect(d,(27,23,27,24),'#516978')
        line(d,[(21,30),(23,29),(26,29),(27,30)],'#78544e')
        line(d,[(17,26),(19,27)],sh)
    else:
        line(d,[(16,19),(20,19)],hair); line(d,[(26,19),(30,18)],hair)
        rect(d,(16,21,20,22),IVORY); rect(d,(26,21,30,22),IVORY)
        rect(d,(18,21,19,23),O); rect(d,(27,21,28,23),O)
        rect(d,(18,21,18,21),SILVER); rect(d,(27,21,27,21),SILVER)
        line(d,[(21,29),(25,29),(27,28)],'#936359')
    line(d,[(23,22),(22,26),(25,26)],sh)
    rect(d,(23,25,24,25),hi)
    # Hair perimeter and broken fringe; every character keeps sprite identifiers.
    poly(d,[(12,21),(11,14),(13,8),(17,4),(24,3),(30,5),(34,10),(34,18),
            (31,20),(30,13),(27,10),(25,13),(22,12),(19,16),(16,14),(15,20)],hair)
    line(d,[(14,13),(16,8),(21,6),(27,6)],shade(hair,1.5),2)
    line(d,[(17,11),(21,8),(25,8)],shade(hair,1.27))
    if style=='swept':
        poly(d,[(12,14),(13,8),(20,4),(29,4),(26,8),(21,12),(17,13),(16,17)],hair)
        line(d,[(15,10),(21,6),(26,5)],shade(hair,1.5))
    if style=='spiky':
        poly(d,[(11,13),(8,7),(14,8),(15,2),(20,5),(23,1),(26,5),(31,2),(31,7),(36,8),(32,14)],hair)
        line(d,[(14,9),(18,7),(21,5)],shade(hair,1.5))
    if style in ('braid','pony'):
        for k in range(7):
            x=32+(k%2); y=24+k*2
            poly(d,[(x,y),(x+3,y-1),(x+4,y+2),(x+1,y+4),(x-1,y+2)],hair)
            line(d,[(x+1,y),(x+2,y+1)],shade(hair,1.5))
        rect(d,(32,39,35,41),RUST)
    if style=='long':
        poly(d,[(12,14),(15,17),(15,29),(13,36),(9,38),(11,29)],hair)
        poly(d,[(32,12),(35,15),(35,29),(39,37),(33,36),(31,28)],hair)
        line(d,[(12,23),(12,32)],shade(hair,1.5))
        line(d,[(34,21),(34,30),(36,34)],shade(hair,1.3))
    if style=='bun':
        d.ellipse((12,0,24,9),fill=hair,outline=O)
        line(d,[(11,5),(27,3)],GOLD,2)
    if feature=='scarf':
        poly(d,[(16,32),(22,35),(29,32),(31,35),(27,39),(18,39),(14,36)],RUST)
        poly(d,[(29,35),(35,38),(34,47),(29,45),(27,39)],'#a34d3f')
        line(d,[(18,35),(22,37),(28,35)],GOLD)
    if feature=='leaf':
        poly(d,[(12,13),(8,6),(10,1),(14,6),(14,12)],SILVER)
        line(d,[(11,4),(13,12)],IVORY)
    if feature=='glasses':
        d.rectangle((15,20,21,24),outline=GOLD); d.rectangle((25,20,31,24),outline=GOLD)
        line(d,[(21,21),(25,21)],GOLD)
    if feature=='band':
        poly(d,[(12,15),(18,12),(25,11),(32,13),(32,16),(25,14),(17,15),(12,18)],RUST)
        line(d,[(16,14),(25,12),(29,13)],GOLD)
    if feature=='scar': line(d,[(29,16),(28,20),(29,25)],'#9b665f')
    if feature=='mask':
        # Mask lowered for dialogue so mouth expression remains readable.
        poly(d,[(14,30),(19,33),(26,34),(31,30),(30,36),(22,38),(16,35)],cd)
        line(d,[(17,33),(23,36),(28,34)],cl)
    if feature=='beard':
        poly(d,[(16,26),(19,29),(22,27),(26,27),(30,25),(29,31),(24,36),(19,33)],hair,None)
        mouthy=30 if emotion=='sad' else 29
        line(d,[(21,mouthy),(24,mouthy-1 if emotion=='sad' else mouthy),(27,mouthy)],skin)
        line(d,[(19,30),(21,32)],shade(hair,1.6))
    if feature=='crown':
        poly(d,[(13,13),(12,5),(17,8),(21,2),(25,7),(31,3),(32,12)],GOLD)
        line(d,[(15,11),(29,10)],IVORY)
        poly(d,[(22,7),(24,9),(22,11),(20,9)],RUST)
        line(d,[(15,26),(17,27)],sh); line(d,[(28,27),(30,26)],sh)
    if feature=='lamp':
        poly(d,[(34,40),(37,37),(40,40),(39,45),(35,45)],GOLD)
        rect(d,(36,40,38,43),IVORY)
    return im.resize((96,96),Image.Resampling.NEAREST)


def tile(kind):
    base={'grass':'#587253','road':'#ad916e','stone':'#697b7d','forest':'#344f42',
          'shallow':'#508b94','deep':'#304d6a','swamp':'#636e4b','sand':'#c5af7a',
          'snow':'#d4dfd4','wood':'#826247','roof':'#8d5044'}[kind]
    im=Image.new('RGB',(32,32),base); d=ImageDraw.Draw(im)
    rng=np.random.default_rng(sum(map(ord,kind)))
    light,dark=shade(base,1.16),shade(base,.78)
    if kind in ('stone','road'):
        if kind=='stone':
            for y in (0,8,16,24):
                line(d,[(0,y),(31,y)],dark)
                offset=(y//8%2)*8
                for x in range(offset,40,16):
                    line(d,[(x%32,y),(x%32,y+7)],dark)
                    line(d,[(x%32+1,y+1),(min(31,x%32+12),y+1)],light)
                    line(d,[(x%32+2,y+6),(min(31,x%32+8),y+6)],shade(base,.9))
        else:
            for _ in range(50):
                x,y=map(int,rng.integers(0,32,2)); d.rectangle((x,y,x+int(rng.integers(1,4)),y+1),fill=light if x%2 else dark)
    elif kind in ('grass','forest','swamp'):
        for _ in range(46):
            x,y=map(int,rng.integers(0,32,2))
            line(d,[(x-1,y+1),(x,y-2),(x+1,y)],light if x%3 else dark)
            rect(d,(x+2,y+1,x+3,y+1),dark)
        if kind=='forest':
            for x,y in ((4,4),(18,13),(7,26),(27,25)):
                poly(d,[(x-3,y),(x,y-2),(x+4,y),(x+1,y+3)],'#71815a',None)
                line(d,[(x-2,y),(x+2,y)],'#a69a66')
        if kind=='swamp':
            for x,y in ((3,7),(15,21),(25,8)):
                d.ellipse((x-4,y-2,x+4,y+2),fill='#414f48')
                line(d,[(x-2,y-1),(x+2,y-1)],'#889377')
    elif kind in ('shallow','deep'):
        for y in range(2,32,6):
            for x in range(-9,39,15):
                ox=(y*3)%13
                pts=[(x+ox,y+1),(x+ox+3,y),(x+ox+8,y),(x+ox+10,y-1)]
                line(d,pts,light)
                line(d,[(x+ox+3,y+2),(x+ox+8,y+2)],dark)
        if kind=='shallow':
            for x,y in ((4,9),(20,21),(27,4)): rect(d,(x,y,x+2,y+1),'#8eafa0')
    elif kind in ('sand','snow'):
        for y in range(1,32,6):
            x=(y*7)%24
            line(d,[(x-4,y+1),(x,y),(x+7,y),(x+10,y+1)],dark if kind=='sand' else '#b0c7c9')
            line(d,[(x-2,y-1),(x+6,y-1)],light)
        for _ in range(35):
            x,y=map(int,rng.integers(0,32,2)); rect(d,(x,y,x+1,y),light if x%2 else shade(base,.9))
    elif kind=='wood':
        for x in range(0,32,8):
            line(d,[(x,0),(x,31)],dark); line(d,[(x+1,0),(x+1,31)],light)
            line(d,[(x+3,1),(x+3,8),(x+5,13),(x+4,21),(x+4,31)],shade(base,.85))
            d.ellipse((x+3,15,x+6,21),outline=dark)
            rect(d,(x+2,2,x+2,3),INK);rect(d,(x+6,28,x+6,29),INK)
    elif kind=='roof':
        for y in range(-8,32,8):
            offset=(y//8%2)*4
            for x in range(-8,40,8):
                xx=x+offset
                poly(d,[(xx,y),(xx+7,y),(xx+7,y+5),(xx+5,y+7),(xx+1,y+7),(xx,y+5)],base,dark)
                line(d,[(xx+1,y+1),(xx+5,y+1),(xx+6,y+4)],light)
    # Matching border samples (not blurred) ensure exact opposite-edge periodicity.
    a=np.array(im); a[-1,:,:]=a[0,:,:]; a[:,-1,:]=a[:,0,:]
    return Image.fromarray(a)


def checker(size):
    im=Image.new('RGB',size,'#24323e'); d=ImageDraw.Draw(im)
    for y in range(0,size[1],8):
        for x in range(0,size[0],8):
            if (x//8+y//8)%2: d.rectangle((x,y,x+7,y+7),fill='#34434c')
    return im

def sheets():
    # Inspect all identities facing south, plus every state/direction for representative.
    sheet=checker((6*180,math.ceil(len(ALL)/6)*150)); d=ImageDraw.Draw(sheet)
    for n,desc in enumerate(ALL):
        x=(n%6)*180;y=(n//6)*150
        d.text((x+6,y+5),desc[0]+' / '+desc[1],fill=IVORY)
        for j,st in enumerate(('idle','attack','cast')):
            fr=sprite(desc,2,st,2).resize((56,84),Image.Resampling.NEAREST)
            sheet.paste(fr,(x+j*58,y+24),fr)
        d.text((x+10,y+120),'idle  strike  cast',fill=SILVER)
    sheet.save(TESTS/'sprites-contact.png')
    ps=checker((5*300,math.ceil(len(PORTRAIT_PEOPLE)/5)*124));d=ImageDraw.Draw(ps)
    for n,desc in enumerate(PORTRAIT_PEOPLE):
        x=(n%5)*300;y=(n//5)*124
        d.text((x+4,y+3),desc[0]+' normal / angry / sad',fill=IVORY)
        for j,em in enumerate(('normal','angry','sad')):
            p=portrait(desc,em);ps.paste(p,(x+j*100,y+22),p)
    ps.save(TESTS/'portraits-contact.png')
    target=checker((768,192))
    src=Image.open(ASSETS/'sprites/shen.png');target.paste(src,(0,0),src)
    target.resize((1536,384),Image.Resampling.NEAREST).save(TESTS/'shen-animation-contact.png')
    ts=Image.new('RGB',(11*100,120),INK);d=ImageDraw.Draw(ts)
    for j,kind in enumerate(('grass','road','stone','forest','shallow','deep','swamp','sand','snow','wood','roof')):
        d.text((j*100+3,3),kind,fill=IVORY)
        t=tile(kind)
        for yy in range(3):
            for xx in range(3):ts.paste(t,(j*100+xx*32,22+yy*32))
    ts.save(TESTS/'tiles-contact.png')


def raster(preview=False):
    entries=[]
    for name in ('sprites','portraits','tiles','audio'): (ASSETS/name).mkdir(parents=True,exist_ok=True)
    TESTS.mkdir(parents=True,exist_ok=True)
    for desc in ([PEOPLE[0]] if preview else ALL):
        atlas=Image.new('RGBA',(768,192))
        for row in range(4):
            for st_idx,st in enumerate(STATES):
                for f in range(4):atlas.paste(sprite(desc,row,st,f),((st_idx*4+f)*32,row*48))
        path=ASSETS/'sprites'/f'{desc[0]}.png';atlas.save(path)
        entries.append(image_entry(path,atlas,'sprite',{'frame_size':[32,48],'columns':24,'rows':4,'states':STATES,'directions':DIRS,'frames_per_state':4,'pivot_pixels':[16,44]}))
    for desc in ([PEOPLE[0]] if preview else PORTRAIT_PEOPLE):
        for emotion in ('normal','angry','sad'):
            im=portrait(desc,emotion);path=ASSETS/'portraits'/f'{desc[0]}-{emotion}.png';im.save(path)
            entries.append(image_entry(path,im,'portrait',{'emotion':emotion,'character':desc[0]}))
    if preview:
        sheet=checker((768,304));d=ImageDraw.Draw(sheet)
        d.text((8,4),'SHEN / ORIGINAL PIXEL TARGET - north, east, south, west; six states',fill=IVORY)
        source=Image.open(ASSETS/'sprites/shen.png');sheet.paste(source,(0,22),source)
        for j,em in enumerate(('normal','angry','sad')):
            p=portrait(PEOPLE[0],em);sheet.paste(p,(j*110+8,210),p)
        sheet.save(TESTS/'asset-target.png')
        print('Preview:',TESTS/'asset-target.png')
        return entries
    for kind in ('grass','road','stone','forest','shallow','deep','swamp','sand','snow','wood','roof'):
        im=tile(kind);path=ASSETS/'tiles'/f'{kind}.png';im.save(path)
        entries.append(image_entry(path,im,'tile',{'seamless_edges':True}))
    sheets()
    return entries


def image_entry(path,im,kind,extra):
    a=np.array(im); alpha=a[:,:,3] if im.mode=='RGBA' else None
    checks={'size_correct':im.size==({'sprite':(768,192),'portrait':(96,96),'tile':(32,32)}[kind]),
            'palette_colors':len(im.getcolors(im.width*im.height) or []),
            'limited_palette':len(im.getcolors(im.width*im.height) or [])<=48,
            'binary_alpha':alpha is None or bool(np.all((alpha==0)|(alpha==255))),
            'has_real_transparency':alpha is None or bool(np.any(alpha==0) and np.any(alpha==255))}
    if kind=='sprite':
        checks['all_96_frames_nonempty']=all(im.crop((x*32,y*48,x*32+32,y*48+48)).getbbox() is not None for y in range(4) for x in range(24))
        checks['direction_rows_distinct']=len({hashlib.sha256(im.crop((0,y*48,768,y*48+48)).tobytes()).hexdigest() for y in range(4)})==4
        checks['states_distinct']=len({hashlib.sha256(im.crop((x*128,96,x*128+128,144)).tobytes()).hexdigest() for x in range(6)})==6
        # Explicit per-animation uniqueness; idle breathing may repeat at the cycle join.
        checks['unique_frames_per_animation']={f'{DIRS[y]}/{st}':len({im.crop(((s*4+f)*32,y*48,(s*4+f+1)*32,y*48+48)).tobytes() for f in range(4)}) for y in range(4) for s,st in enumerate(STATES)}
        checks['all_animation_keys_unique']=all(n==4 for n in checks['unique_frames_per_animation'].values())
    if kind=='tile':checks['opposite_edges_equal']=bool(np.array_equal(a[0],a[-1]) and np.array_equal(a[:,0],a[:,-1]))
    passed=all(v for k,v in checks.items() if isinstance(v,bool))
    return entry(path,kind,{'dimensions':list(im.size),'mode':im.mode,**extra,'checks':checks,'technical_checks_passed':passed})


def entry(path,kind,extra):
    return {'id':path.stem,'path':path.relative_to(ROOT).as_posix(),'kind':kind,'source':'Original procedural','license':'CC0-1.0','authoring':'Project-authored deterministic Python / Blender synthesis; no external media',**extra}


def envelope(n,attack=.02,release=.15):
    env=np.ones(n,dtype=np.float64)
    a=min(n//2,max(2,int(attack*SR))); r=min(n-a,max(2,int(release*SR)))
    env[:a]=np.sin(np.linspace(0,math.pi/2,a))**2
    env[-r:]=np.cos(np.linspace(0,math.pi/2,r))**2
    return env


def voice(midi,seconds,instrument,seed=0):
    n=max(8,int(seconds*SR));t=np.arange(n)/SR
    f=440*2**((midi-69)/12)
    phase=2*math.pi*f*t
    if instrument=='strings':
        vib=.012*np.sin(2*math.pi*5.2*t)
        # Band-limited additive bowed string; tiny detune gives ensemble width.
        v=sum(np.sin(phase*k+vib*k)/k**1.45 for k in range(1,9))
        v+=.22*np.sin(phase*1.003)
        return v*envelope(n,.09,min(.22,seconds*.3))*.55
    if instrument=='flute':
        v=np.sin(phase+.018*np.sin(2*math.pi*4.6*t))+.14*np.sin(2*phase)+.04*np.sin(3*phase)
        return v*envelope(n,.045,min(.16,seconds*.25))*.7
    if instrument=='lute':
        v=sum(np.sin(phase*k+.11*k)*np.exp(-t*(2+k*.7))/k**1.35 for k in range(1,10))
        return v*envelope(n,.004,.08)
    if instrument=='horn':
        v=sum(np.sin(phase*k)/k**1.2 for k in range(1,7))
        return v*envelope(n,.09,.18)*.48
    if instrument=='bell':
        v=sum(np.sin(phase*ratio)*amp*np.exp(-t*decay) for ratio,amp,decay in [(1,1,2),(2.01,.4,3),(2.76,.18,4),(4.07,.1,5)])
        return v*envelope(n,.003,.08)*.7
    raise ValueError(instrument)


def drum(seconds,kind,seed):
    n=int(seconds*SR);t=np.arange(n)/SR;rng=np.random.default_rng(seed);noise=rng.normal(0,1,n)
    if kind=='low':
        phase=2*math.pi*(48*t+40*.026*(1-np.exp(-t/.026)))
        v=np.sin(phase)*np.exp(-t*12)+.12*noise*np.exp(-t*65)
    elif kind=='frame':
        v=.5*np.sin(2*math.pi*146*t)*np.exp(-t*24)+.3*np.convolve(noise,np.ones(4)/4,'same')*np.exp(-t*32)
    else: v=(noise-np.convolve(noise,np.ones(6)/6,'same'))*np.exp(-t*70)*.12
    return v*envelope(n,.001,.025)


def add_wrap(track,v,start,amplitude,pan):
    i=int(round(start*SR))%len(track)
    p=np.array([math.cos((pan+1)*math.pi/4),math.sin((pan+1)*math.pi/4)])
    v=np.asarray(v)[:,None]*p[None,:]*amplitude
    while len(v):
        count=min(len(track)-i,len(v));track[i:i+count]+=v[:count];v=v[count:];i=0

MUSIC = {
 'title':(88,50,'dorian',[0,3,5,0,6,3,4,0],[0,2,4,6,5,4,2,1,0,4,3,2,5,4,1,0]),
 'world':(104,55,'major',[0,4,5,3,0,2,4,0],[0,4,2,1,3,5,4,2,6,5,3,2,4,1,2,0]),
 'story':(92,57,'major',[0,5,3,4,0,3,1,4],[2,4,3,1,0,2,5,4,3,2,1,5,4,2,1,0]),
 'tension':(80,48,'minor',[0,5,1,4,0,3,6,4],[0,1,4,3,1,0,6,4,3,1,2,0,4,3,1,0]),
 'battle':(120,50,'dorian',[0,6,3,4,0,3,6,4],[0,4,0,2,5,4,2,1,3,6,5,3,4,2,1,0]),
 'boss':(128,46,'minor',[0,1,0,5,3,1,6,4],[0,1,4,1,0,6,3,4,1,2,5,4,6,3,1,0]),
 'victory':(112,55,'major',[0,3,4,0,5,3,4,0],[0,2,4,5,4,6,5,4,2,4,6,7,5,4,2,0]),
 'defeat':(72,50,'minor',[0,5,3,4,0,6,5,0],[7,5,4,3,5,4,2,1,4,3,2,0,2,1,4,0]),
}


def music(name):
    bpm,key,mode,progression,motif=MUSIC[name]
    scale={'major':[0,2,4,5,7,9,11],'minor':[0,2,3,5,7,8,10],'dorian':[0,2,3,5,7,9,10]}[mode]
    beat=60/bpm;length=round(8*4*beat*SR);out=np.zeros((length,2),np.float64)
    def pitch(degree,octave=0):return key+scale[degree%7]+12*(degree//7+octave)
    busy=name in ('battle','boss','victory')
    for bar,root in enumerate(progression):
        start=bar*4*beat
        # Independent sustained strings, pizzicato/lute, bass, melody, countermelody and percussion.
        for k,deg in enumerate((root,root+2,root+4)):
            add_wrap(out,voice(pitch(deg),4.35*beat,'strings'),start,.10 if busy else .115,[-.65,.4,.72][k])
        add_wrap(out,voice(pitch(root,-1),3.95*beat,'strings'),start,.19,-.12)
        arp=(0,2,4,2,0,4,2,4) if bar%2==0 else (0,4,2,4,2,0,4,2)
        for j,a in enumerate(arp):
            add_wrap(out,voice(pitch(root+a,1),beat*.84,'lute'),start+j*.5*beat,.20 if name!='tension' else .10,-.48)
        # A/B phrases and a varied answer in bars 5-8; composed directly for this project.
        for j in range(2):
            deg=motif[bar*2+j]
            dur=beat*(1.45 if busy else 1.8)
            add_wrap(out,voice(pitch(deg,1),dur,'horn' if name in ('battle','boss') else 'flute'),start+(j*2+.12)*beat,.23,.28)
        if bar%2==1 or busy:
            for j in range(2):
                deg=root+([4,2] if bar%4<2 else [2,0])[j]
                add_wrap(out,voice(pitch(deg,1),beat*1.6,'flute'),start+(j*2+.75)*beat,.08,-.1)
        if name in ('tension','boss'):
            add_wrap(out,voice(pitch(root+7),beat*2.8,'bell'),start+beat*2.5,.13,.6)
        for j in range(4):
            if busy or j in (0,2):
                add_wrap(out,drum(.38,'low' if j%2==0 else 'frame',bar*17+j),start+j*beat,.20 if busy else .085,0)
            if busy or name in ('world','story'):
                add_wrap(out,drum(.16,'hat',100+bar*17+j),start+(j+.5)*beat,.22,-.25)
    # Circular room reflections carry tails across the loop; no fade-to-silence endings.
    dry=out.copy()
    for sec,gain in ((.071,.09),(.139,.065),(.237,.04)):
        out+=np.roll(dry,int(sec*SR),axis=0)[:,::-1]*gain
    return out,{'bpm':bpm,'bars':8,'time_signature':'4/4','mode':mode,'key_midi':key,
               'voices':['bowed strings','bass strings','lute','flute','horn' if busy else 'flute answer','frame drum','low drum'],
               'composition':'Original modal A/B phrases and independent counterpoint; no melody sources','loop':True}


def effect(name):
    idx=SFX.index(name);rng=np.random.default_rng(731+idx)
    durations={'rain':2.4,'snow':2.,'revive':1.5,'level':1.35,'victory':1.5,'defeat':1.4,'heal':1.15,'bell':1.4,'dark':1.1}
    seconds=durations.get(name,.6 if name in ('fire','water','wind','earth','persuadeOk','persuadeNo') else .32)
    n=int(seconds*SR);t=np.arange(n)/SR;noise=rng.normal(size=n)
    low=np.convolve(noise,np.ones(24)/24,'same');high=noise-np.convolve(noise,np.ones(7)/7,'same')
    out=np.zeros((n,2),np.float64)
    def add(v,at=0,amp=1,pan=0):
        start=int(at*SR);count=min(len(v),n-start)
        if count>0:out[start:start+count]+=v[:count,None]*amp*np.array([math.cos((pan+1)*math.pi/4),math.sin((pan+1)*math.pi/4)])
    if name in ('cursor','confirm','cancel','menu','card','coin','page'):
        notes={'cursor':[84],'confirm':[72,79],'cancel':[70,65],'menu':[67,74,79],'card':[79,86],'coin':[91,98],'page':[65]}[name]
        for j,note in enumerate(notes):add(voice(note,.18,'bell' if name=='coin' else 'lute'),j*.06,.5)
        if name in ('page','card'):add(high*np.exp(-t*14)*.1)
    elif name.startswith('step'):
        v={'stepGrass':low*1.8+high*.10,'stepStone':noise*.3+np.sin(2*math.pi*180*t)*.5,
           'stepWater':low*2+np.sin(2*math.pi*(400*t-260*t*t))*.3}[name]
        add(v*np.exp(-t*24)*envelope(n,.002,.03))
        add(v[:n//2]*np.exp(-np.arange(n//2)/SR*40),.09,.3)
    elif name in ('sword','arrow','dodge','shield','critical','down'):
        if name in ('sword','shield','critical'):
            v=sum(np.sin(2*math.pi*f*t)*np.exp(-t*d) for f,d in [(480,18),(733,22),(1171,28),(1793,38)])*.2
            v+=high*np.exp(-t*30)*.25
            add(v*envelope(n,.001,.04))
            if name=='critical':add(np.sin(2*math.pi*(90*t+50*.02*(1-np.exp(-t/.02))))*np.exp(-t*13),0,.7)
        elif name=='down':add((low*2+np.sin(2*math.pi*58*t))*np.exp(-t*13)*envelope(n,.003,.04))
        else:
            add((high*.3+np.sin(2*math.pi*(1800*t-1300*t*t))*.1)*np.sin(np.pi*np.arange(n)/n)**2*np.exp(-t*6))
    elif name in ('fire','water','wind','earth','rain','snow','dark'):
        if name=='fire':v=(low*1.5+high*.22)*np.exp(-t*4)+np.sin(2*math.pi*66*t)*np.exp(-t*9)
        elif name=='water':v=low+sum(np.sin(2*math.pi*(f*t-130*t*t))*np.exp(-t*(4+j)) for j,f in enumerate((480,710,930)))*.12
        elif name=='wind':v=low*2*(.6+.4*np.sin(2*math.pi*2*t))+high*.04
        elif name=='earth':v=low*2+np.sin(2*math.pi*45*t)*np.exp(-t*5)
        elif name=='dark':v=np.sin(2*math.pi*73.42*t)+.4*np.sin(2*math.pi*77.78*t)+low*.4
        elif name=='rain':v=high*.12+low*.9
        else:v=low*.45+high*.014+np.sin(2*math.pi*1500*t)*.008
        add(v*envelope(n,.07,.22),0,.7)
    else:
        notes={'light':[79,86,91],'heal':[72,76,79,84],'level':[60,64,67,72,79],
               'persuadeOk':[67,71,74],'persuadeNo':[66,61], 'victory':[60,67,72,76,79],
               'defeat':[67,63,60,55],'revive':[55,62,67,74,79],'bell':[76]}[name]
        for j,note in enumerate(notes):add(voice(note,min(seconds,.7),'bell' if name in ('light','revive','bell') else 'lute'),j*seconds/(len(notes)+2),.5,(-.2 if j%2 else .2))
    return out,{'loop':name in ('rain','snow'),'sfx_id':name}


def save_audio(path,x,meta):
    x=x-x.mean(axis=0,keepdims=True)
    if meta.get('loop'):
        # Tiny local bridge is periodic and has continuous endpoint value; the musical
        # tails remain at full level. This is not a global fade at the loop end.
        k=128
        junction=(x[0]+x[-1])/2
        ramp=np.linspace(1,0,k)[:,None]**2
        x[:k]+=(junction-x[0])*ramp
        x[-k:]+=(junction-x[-1])*ramp[::-1]
        x[-1]=x[0]
    else:x*=envelope(len(x),.002,.035)[:,None]
    rms=float(np.sqrt(np.mean(x*x)));peak=float(np.max(np.abs(x)))
    target_db=-22 if 'bpm' in meta else (-27 if path.stem in ('sfx_rain','sfx_snow') else -20)
    gain=min(10**(target_db/20)/max(rms,1e-12),10**(-3.5/20)/max(peak,1e-12))
    x*=gain
    samples=np.rint(x*32767).astype('<i2')
    with wave.open(str(path),'wb') as w:w.setnchannels(2);w.setsampwidth(2);w.setframerate(SR);w.writeframes(samples.tobytes())
    # Verify the FILE after PCM quantization, not merely the floating point source.
    with wave.open(str(path),'rb') as w:
        y=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').reshape(-1,2).astype(np.float64)/32768
        channels=w.getnchannels();rate=w.getframerate()
    peak=float(np.max(np.abs(y))); rms=float(np.sqrt(np.mean(y*y)))
    end_rms=float(np.sqrt(np.mean(y[-min(SR,len(y)): ]**2)))
    start_rms=float(np.sqrt(np.mean(y[:min(SR,len(y))]**2)))
    checks={'sample_peak':peak,'peak_dbfs':round(20*np.log10(max(peak,1e-12)),4),
            'rms':rms,'rms_dbfs':round(20*np.log10(max(rms,1e-12)),4),
            'dc_offset':list(y.mean(axis=0)),'clipped_samples':int(np.sum(np.abs(y)>=32767/32768)),
            'loop_endpoint_delta':float(np.max(np.abs(y[-1]-y[0]))),
            'first_second_rms':start_rms,'last_second_rms':end_rms,
            'has_signal':rms>1e-5,'no_clipping':peak<.708,'rate_valid':rate in (24000,32000)}
    if meta.get('loop'):checks['continuous_nonsilent_loop']=checks['loop_endpoint_delta']<=1/32768 and end_rms>rms*.2
    passed=all(v for v in checks.values() if isinstance(v,bool))
    return entry(path,'music' if 'bpm' in meta else 'sfx',{'sample_rate':rate,'channels':channels,'bits_per_sample':16,
            'duration_seconds':round(len(y)/rate,6),'normalization_target_rms_dbfs':target_db,'peak_ceiling_dbfs':-3.5,
            'normalization_gain':gain,**meta,'checks':checks,'technical_checks_passed':passed})


def manifest(entries):
    data={'schema_version':2,'project':'Grey Crown','source':'Original procedural','license':'CC0-1.0',
          'art_direction':{'palette':[O,INK,SILVER,GOLD,RUST,IVORY],
             'style':'Hand-authored stepped pixel clusters, upper-left light, dark blue outlines, rust/pine/ivory accents',
             'sprite_sampling':'nearest, no mipmaps','model_up':'glTF +Y; author Blender +Z; one unit = one meter'},
          'generation':{'raster_audio':'python scripts/generate_assets.py','all':'python scripts/generate_assets.py --all',
             'models':'Blender 5.2 --background --python scripts/generate_models.py','seed':'deterministic per asset',
             'external_media_used':False,'visual_inspection':'Native-grid representative and contact sheets generated for inspection; in-game acceptance performed by main integration task'},
          'assets':entries,'technical_checks_passed':all(e['technical_checks_passed'] for e in entries)}
    existing=ASSETS/'assets-manifest.json'
    if existing.exists():
        previous=json.loads(existing.read_text(encoding='utf-8'))
        data['assets'] += [e for e in previous.get('assets',[]) if e.get('kind')=='model']
        data['technical_checks_passed']=all(e['technical_checks_passed'] for e in data['assets'])
    existing.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
    report={'source':'Original procedural','counts':{k:sum(e['kind']==k for e in data['assets']) for k in ('sprite','portrait','tile','music','sfx','model')},
            'technical_checks_passed':data['technical_checks_passed'],
            'contact_sheets':['tests/asset-target.png','tests/sprites-contact.png','tests/portraits-contact.png','tests/shen-animation-contact.png','tests/tiles-contact.png'],
            'assets':[{k:e[k] for k in ('id','kind','path','checks','technical_checks_passed')} for e in data['assets']]}
    (TESTS/'assets_report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    if not data['technical_checks_passed']:raise RuntimeError('Asset validation failed; see tests/assets_report.json')


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--preview',action='store_true');p.add_argument('--all',action='store_true');p.add_argument('--raster-only',action='store_true');args=p.parse_args()
    entries=raster(args.preview)
    if args.preview:return
    if not args.raster_only:
        for name in MUSIC:
            print('Composing',name,flush=True);x,meta=music(name);entries.append(save_audio(ASSETS/'audio'/f'{name}.wav',x,meta))
        for name in SFX:
            x,meta=effect(name);entries.append(save_audio(ASSETS/'audio'/f'sfx_{name}.wav',x,meta))
    manifest(entries)
    if args.all:
        blender=Path('C:/Program Files/Blender Foundation/Blender 5.2/blender.exe')
        subprocess.run([str(blender),'--background','--factory-startup','--python-exit-code','1','--python',str(ROOT/'scripts/generate_models.py')],check=True)
    print('Finished. See tests/assets_report.json and contact PNGs.',flush=True)

if __name__=='__main__':main()
