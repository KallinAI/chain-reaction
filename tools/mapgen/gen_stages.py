import json, math, random, re, sys
sys.path.insert(0, '/tmp/towers_dev')
W, H, TILE = 24, 17, 20
def center(c): return (c[0]*TILE+10, c[1]*TILE+10)
def seg_dist(p,a,b):
    ax,ay=a; bx,by=b; px,py=p; dx,dy=bx-ax,by-ay; L=dx*dx+dy*dy
    t=0 if L==0 else max(0,min(1,((px-ax)*dx+(py-ay)*dy)/L))
    return math.hypot(px-(ax+t*dx), py-(ay+t*dy))
def samples(pts, step=4):
    out=[]
    for a,b in zip(pts,pts[1:]):
        L=math.hypot(b[0]-a[0],b[1]-a[1]); n=max(1,int(L/step))
        for i in range(n): out.append((a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n))
    return out
def cells_of(a, b):
    out=[]; x,y=a; dx=(b[0]>x)-(b[0]<x); dy=(b[1]>y)-(b[1]<y)
    while (x,y)!=tuple(b): out.append((x,y)); x+=dx; y+=dy
    out.append(tuple(b)); return out
def path_len(path): return sum(abs(b[0]-a[0])+abs(b[1]-a[1]) for a,b in zip(path,path[1:]))

def snake(rng, lo, hi, gap=3):
    edge=rng.choice('LRTB')
    if edge=='L': cur=(-1, rng.randint(1,15)); d=(1,0)
    elif edge=='R': cur=(24, rng.randint(1,15)); d=(-1,0)
    elif edge=='T': cur=(rng.randint(1,22), -1); d=(0,1)
    else: cur=(rng.randint(1,22), 17); d=(0,-1)
    pts=[cur]; segs=[]
    for _ in range(40):
        if path_len(pts) >= rng.randint(lo, hi): break
        ok=False
        for _try in range(20):
            n=rng.randint(4, 13)
            nx, ny = cur[0]+d[0]*n, cur[1]+d[1]*n
            nx=max(1,min(22,nx)); ny=max(1,min(15,ny))
            if (nx,ny)==cur or abs(nx-cur[0])+abs(ny-cur[1])<3: d=rng.choice([(d[1],d[0]),(-d[1],-d[0])]); continue
            cs=cells_of(cur,(nx,ny))[1:]
            bad=False
            for s in segs[:-1]:
                for c in cs:
                    if min(max(abs(c[0]-o[0]),abs(c[1]-o[1])) for o in s) < gap: bad=True; break
                if bad: break
            if bad: d=rng.choice([(d[1],d[0]),(-d[1],-d[0])]); continue
            segs.append(cells_of(cur,(nx,ny))); cur=(nx,ny); pts.append(cur); ok=True
            d=rng.choice([(d[1],d[0]),(-d[1],-d[0])]); break
        if not ok: return None
    L=path_len(pts)
    if L<lo or L>hi+10: return None
    end=pts[-1]
    if not (2<=end[0]<=21 and 2<=end[1]<=14): return None
    return [list(p) for p in pts]

def second_lane(rng, main, gap=2):
    """A second entry that merges into the main path partway along."""
    mcells=[]
    for a,b in zip(main,main[1:]): mcells+=cells_of(tuple(a),tuple(b))
    L=len(mcells)
    for _ in range(300):
        j=rng.randint(int(L*0.4), int(L*0.7)); jc=mcells[j]
        edge=rng.choice('LRTB')
        if edge=='L': s=(-1, rng.randint(1,15))
        elif edge=='R': s=(24, rng.randint(1,15))
        elif edge=='T': s=(rng.randint(1,22), -1)
        else: s=(rng.randint(1,22), 17)
        if math.hypot(s[0]-main[0][0], s[1]-main[0][1]) < 8: continue
        # L-shaped route: along the entry axis, then straight to the junction.
        if edge in 'LR': corner=(jc[0], s[1])
        else: corner=(s[0], jc[1])
        route=[s, corner, jc] if corner not in (s, jc) else [s, jc]
        if any(not (r[0]==jc[0] or r[1]==jc[1]) for r in route[1:2]): pass
        cs=[]
        for a,b in zip(route,route[1:]):
            if a[0]!=b[0] and a[1]!=b[1]: cs=None; break
            cs+=cells_of(a,b)
        if not cs: continue
        near_j=set(c for c in mcells[max(0,j-3):j+4])
        bad=False
        for c in cs[:-3]:
            if 0<=c[0]<W and 0<=c[1]<H and min(max(abs(c[0]-o[0]),abs(c[1]-o[1])) for o in mcells if o not in near_j) < gap: bad=True; break
        if bad: continue
        if len([c for c in cs if 0<=c[0]<W and 0<=c[1]<H]) < 8: continue
        # Full lane = route to the junction, then the rest of the main path.
        seg_i=-1
        for i,(a,b) in enumerate(zip(main,main[1:])):
            if (a[0]==b[0]==jc[0] and min(a[1],b[1])<=jc[1]<=max(a[1],b[1])) or (a[1]==b[1]==jc[1] and min(a[0],b[0])<=jc[0]<=max(a[0],b[0])):
                seg_i=i
        if seg_i<0: continue
        lane=[list(r) for r in route]+[list(p) for p in main[seg_i+1:]]
        if lane[len(route)-1]==lane[len(route)]: lane.pop(len(route))
        ok=all(a[0]==b[0] or a[1]==b[1] for a,b in zip(lane,lane[1:]))
        if not ok: continue
        return lane
    return None

def pads_for(paths, count=12, rng_r=70):
    lanes=[[center(c) for c in p] for p in paths]
    sm=[s for l in lanes for s in samples(l)]
    core=lanes[0][-1]
    cands=[]
    for x in range(W):
        for y in range(H):
            c=center((x,y))
            d=min(seg_dist(c,a,b) for l in lanes for a,b in zip(l,l[1:]))
            if d<26 or d>52: continue
            if math.hypot(c[0]-core[0],c[1]-core[1])<34: continue
            score=sum(1 for s in sm if math.hypot(s[0]-c[0],s[1]-c[1])<=rng_r)
            cands.append((score,x,y))
    cands.sort(reverse=True)
    picked=[]
    for sc,x,y in cands:
        if all(max(abs(x-px),abs(y-py))>=3 for px,py in picked): picked.append((x,y))
        if len(picked)>=count: break
    return [list(p) for p in picked]

def render(paths):
    g=[['.' for _ in range(W)] for _ in range(H)]
    for k,p in enumerate(paths):
        pts=[center(c) for c in p]
        for y in range(H):
            for x in range(W):
                if min(seg_dist(center((x,y)),a,b) for a,b in zip(pts,pts[1:]))<11 and g[y][x]=='.': g[y][x]='#' if k==0 else '='
    ex,ey=paths[0][-1]; g[ey][ex]='C'
    return "\n".join("".join(r) for r in g)
