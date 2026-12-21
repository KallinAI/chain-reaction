import json, math, sys
TILE=20; W=24; H=17
def center(c): return (c[0]*TILE+10, c[1]*TILE+10)
def seg_dist(p,a,b):
    ax,ay=a; bx,by=b; px,py=p
    dx,dy=bx-ax,by-ay; L=dx*dx+dy*dy
    t=0 if L==0 else max(0,min(1,((px-ax)*dx+(py-ay)*dy)/L))
    return math.hypot(px-(ax+t*dx), py-(ay+t*dy))
def samples(pts, step=4):
    out=[]
    for a,b in zip(pts,pts[1:]):
        L=math.hypot(b[0]-a[0],b[1]-a[1]); n=max(1,int(L/step))
        for i in range(n): out.append((a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n))
    return out
def pads_for(path, count=12, rng=70):
    pts=[center(c) for c in path]
    sm=samples(pts)
    core=pts[-1]; start=pts[0]
    cands=[]
    for x in range(W):
        for y in range(H):
            c=center((x,y))
            d=min(seg_dist(c,a,b) for a,b in zip(pts,pts[1:]))
            if d<26 or d>52: continue
            if math.hypot(c[0]-core[0],c[1]-core[1])<34: continue
            score=sum(1 for s in sm if math.hypot(s[0]-c[0],s[1]-c[1])<=rng)
            cands.append((score,x,y))
    cands.sort(reverse=True)
    picked=[]
    for sc,x,y in cands:
        if all(max(abs(x-px),abs(y-py))>=3 for px,py in picked):
            picked.append((x,y))
        if len(picked)>=count: break
    return [list(p) for p in picked], len(sm)*4
def render(path,pads):
    pts=[center(c) for c in path]
    g=[['.' for _ in range(W)] for _ in range(H)]
    for y in range(H):
        for x in range(W):
            c=center((x,y))
            if min(seg_dist(c,a,b) for a,b in zip(pts,pts[1:]))<11: g[y][x]='#'
    for x,y in pads: g[y][x]='P'
    ex,ey=path[-1]
    if 0<=ex<W and 0<=ey<H: g[ey][ex]='C'
    return "\n".join("".join(r) for r in g)
