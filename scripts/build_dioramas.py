"""Build the two original low-poly Suzhou dioramas and their map thumbnails."""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw


ASSETS = Path(__file__).resolve().parents[1] / "ios/SuzhouWalk/Assets.xcassets"
SLATE, PLASTER, TIMBER = "#46585a", "#f1e4ce", "#925941"
BRICK, WATER, STONE = "#be916a", "#72aaa6", "#a9a89a"


class Model:
    def __init__(self):
        self.faces = []

    def face(self, color, points):
        self.faces.append([color, [[round(v, 3) for v in p] for p in points]])

    def loft(self, color, rings):
        self.face(color, list(reversed(rings[0])))
        for lower, upper in zip(rings, rings[1:]):
            for i in range(len(lower)):
                j = (i + 1) % len(lower)
                self.face(color, [lower[i], lower[j], upper[j], upper[i]])
        self.face(color, rings[-1])

    def box(self, x, z, y, w, d, h, color):
        self.loft(color, [[(x+a*w/2, level, z+b*d/2) for a,b in
                           [(-1,-1),(-1,1),(1,1),(1,-1)]] for level in (y, y+h)])

    def round(self, x, z, levels, color, sides=8):
        self.loft(color, [[(x+r*math.cos(-i*math.tau/sides), y, z+r*math.sin(-i*math.tau/sides))
                           for i in range(sides)] for y,r in levels])

    def house(self, x, z, w=2.4):
        self.box(x,z,0,w,1.8,1.65,PLASTER)
        self.box(x,z+.91,0,.48,.04,1.15,TIMBER)
        for dx in (-.72,.72):
            self.box(x+dx,z+.92,.62,.46,.04,.52,SLATE)
        self.loft(SLATE, [[(x+side*(w/2+.17),1.57,z-1.13),
                           (x+side*(w/2+.17),1.57,z+1.13),
                           (x+side*(w/2+.17),2.35,z)] for side in (-1,1)])

    def person(self,x,z,coat):
        for dx in (-.10,.10):
            self.box(x+dx,z,0,.12,.18,.36,SLATE)
        self.round(x,z,[(.29,.27),(.79,.18),(.89,.15)],coat)
        self.round(x,z,[(.88,.10),(1.0,.15),(1.14,.13)],"#d4a477")
        self.round(x,z,[(1.11,.20),(1.24,.07)],SLATE)


def build(tower):
    m=Model()
    m.box(0,0,-.55,12,9,.55,"#acb599")
    m.box(0,2.95,.01,12,1.85,.07,WATER)
    m.box(0,1.83,.01,12,.34,.15,STONE)
    for x,z in [(-4,-2.4),(-4,-.1),(3.9,-2.8)]:
        m.house(x,z)
    if tower:
        for i in range(7):
            y,r=i*.90,1.46-i*.115
            m.round(.35,-.55,[(y,r),(y+.71,r*.92)],BRICK)
            for side in range(8):
                angle=(side+.5)*math.tau/8
                m.round(.35+math.cos(angle)*r*.91,-.55+math.sin(angle)*r*.91,
                        [(y+.20,.095),(y+.49,.095),(y+.58,.025)],SLATE)
            m.round(.35,-.55,[(y+.69,r*1.16),(y+.77,r*1.18),(y+.90,r*.85)],SLATE)
        m.round(.35,-.55,[(6.3,.23),(6.97,.035)],TIMBER)
    else:
        # Open water gate with a voussoir arch visible from either bank.
        for x in (-1.52,1.52):
            m.box(x,1,.0,1.35,1.8,2.65,STONE)
        for i in range(12):
            angles=[math.pi*i/12,math.pi*(i+1)/12]
            m.loft(BRICK, [[(r*math.cos(a),.91+r*math.sin(a),z)
                            for r,a in [(1,angles[0]),(1,angles[1]),(1.35,angles[1]),(1.35,angles[0])]]
                           for z in (.08,1.92)])
        m.box(0,1,2.25,4.4,1.85,.4,STONE)
        m.box(0,1,2.65,3.65,1.62,.84,PLASTER)
        m.loft(SLATE, [[(a*w,y,1+b*d) for a,b in [(-1,-1),(-1,1),(1,1),(1,-1)]]
                       for y,w,d in [(3.45,2.24,1.18),(4.18,1.63,.21)]])
    for x,z,color in [(-2.5,1.3,"#bc6147"),(2.9,1.1,"#4c7684"),(3.7,.65,"#a58142")]:
        m.person(x,z,color)
    return m


def save(name,model):
    dataset=ASSETS/(name+".dataset")
    images=ASSETS/(name+"Pin.imageset")
    for folder in (dataset,images):
        folder.mkdir(exist_ok=True)
    def write(folder,filename,data):
        (folder/filename).write_text(json.dumps(data,separators=(",",":")),encoding="utf8")
    write(dataset,"mesh.json",model.faces)
    info={"author":"xcode","version":1}
    write(dataset,"Contents.json",{"info":info,"data":[{"idiom":"universal","filename":"mesh.json"}]})
    write(images,"Contents.json",{"info":info,"images":[{"idiom":"universal","filename":"view.png"}]})
    img=Image.new("RGBA",(820,760));draw=ImageDraw.Draw(img)
    def project(p):
        x,y,z=p
        return ((x*.86-z*.51)*47+410,(x*.21+z*.36-y*.91)*47+448)
    def depth(face):
        return sum(x*.51+y*.46+z*.86 for x,y,z in face[1])/len(face[1])
    for color,points in sorted(model.faces,key=depth):
        p,q,r=points[:3]
        a,b=[q[i]-p[i] for i in range(3)],[r[i]-p[i] for i in range(3)]
        normal=[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
        length=math.sqrt(sum(v*v for v in normal)) or 1
        shade=.79+.21*abs(sum(v*k for v,k in zip(normal,(-.5,.85,.15)))/length)
        rgb=tuple(round(int(color[i:i+2],16)*shade) for i in (1,3,5))
        draw.polygon([project(pt) for pt in points],fill=rgb)
    bounds=img.getbbox()
    img.crop(bounds).resize((480,round(480*(bounds[3]-bounds[1])/(bounds[2]-bounds[0]))),Image.Resampling.LANCZOS).save(images/"view.png")


if __name__=="__main__":
    save("TigerHill",build(True))
    save("PanGate",build(False))
