"""Generate independent 128-target bank shader trees with the 1.0.1 literal renderer."""
from pathlib import Path
import math,json,numpy as np
P=Path(__file__).parent.parent
gals=json.loads((P/'catalogue.json').read_text())['galaxies']
R=np.array([[-0.0548755604,-0.8734370902,-0.4838350155],[0.4941094279,-0.4448296300,0.7469822445],[-0.8676661490,-0.1980763734,0.4559837762]])
def norm(x):return x/np.linalg.norm(x,axis=-1,keepdims=True)
def to_elite(v):
    x,y,z=R@v;return norm(np.array([-y,z,x]))
def basis(g):
    a,d=map(math.radians,(g['ra_deg'],g['dec_deg']))
    return to_elite(np.array([math.cos(d)*math.cos(a),math.cos(d)*math.sin(a),math.sin(d)])),to_elite(np.array([-math.sin(a),math.cos(a),0])),to_elite(np.array([-math.sin(d)*math.cos(a),-math.sin(d)*math.sin(a),math.cos(d)]))
B=[basis(g) for g in gals]
C=np.array([b[0] for b in B])
H=np.array([math.tan(math.radians(g['fov_deg']*max(1,g['showcase_scale'])/2)) for g in gals])
radii=np.arctan(np.sqrt(2)*H)
def node(ids):
    pts=C[ids];v=pts.sum(axis=0)
    axis=norm(v) if np.linalg.norm(v)>1e-8 else pts[0]
    radius=min(math.pi,float(np.max(np.arccos(np.clip(pts@axis,-1,1))+radii[ids]))+.00005)
    nd={'ids':ids,'axis':axis,'threshold':max(-1.00001,math.cos(radius)-2e-6)}
    if len(ids)>4:
        a,b=np.unravel_index(np.argmin(pts@pts.T), (len(ids),len(ids)))
        scores=pts@(pts[a]-pts[b])
        group=[ids[j] for j in np.flatnonzero(scores>=0)];other=[ids[j] for j in np.flatnonzero(scores<0)]
        if min(len(group),len(other))<max(1,len(ids)//7):
            order=np.argsort(scores);mid=len(ids)//2
            group=[ids[j] for j in order[:mid]];other=[ids[j] for j in order[mid:]]
        assert group and other and len(group)+len(other)==len(ids)
        nd['children']=[node(group),node(other)]
    return nd
def query(d,nd,stats):
    stats[0]+=1
    if d@nd['axis']<nd['threshold']:return []
    if 'children' in nd:
        out=[]
        for ch in nd['children']:out+=query(d,ch,stats)
        return out
    stats[1]+=len(nd['ids']);return nd['ids']
def vec(v):return 'float3('+','.join(f'{x:.10f}' for x in v)+')'
# The exact helper with proven 128 pixel texture sampling and no dynamic arrays.
fallback=(P/'source/fallback_eight.hlsl').read_text()
head=fallback.split('    // M81',1)[0].replace('public Pan-STARRS DR1 HiPS optical display-color cutouts.', 'public optical survey display-color cutouts.')
assert 'float3 light=0.0;' in head
def render(nd,mode,indent='    '):
    s=indent+f'[branch] if(dot(d,{vec(nd["axis"])}) >= {nd["threshold"]:.10f}) {{\n'
    if 'children' in nd:
        for ch in nd['children']:s+=render(ch,mode,indent+'    ')
    else:
        for i in nd['ids']:
            g=gals[i];c,e,n=B[i]
            h=math.tan(math.radians(g['fov_deg']/2*(g['showcase_scale'] if mode else 1.0)))
            edge=1/math.sqrt(1+2*h*h)-1e-7
            gain=g['gain']*(.57 if mode else .37)
            s+=indent+'    '+f'// {g["name"]}\n'
            s+=indent+'    '+f'light += galaxy(d,footprint,{vec(c)},{vec(e)},{vec(n)},{h:.10f},{edge:.10f},int2({(i%128)%16},{(i%128)//16}),{gain:.6f});\n'
    return s+indent+'}\n'


# Each added real-size shader is an independent 128-target bank.
rng=np.random.default_rng(42)
for bank in (2,3,4):
    ids=list(range((bank-1)*128,bank*128))
    tree=node(ids)
    for i in ids:
        c,e,n=B[i]
        h=math.tan(math.radians(gals[i]['fov_deg']/2))
        for u,v in [(0,0),(1,1),(-1,-1),(1,-1),(-1,1)]+list(rng.uniform(-1,1,(100,2))):
            assert i in query(norm(c+h*u*e+h*v*n),tree,[0,0]),(bank,i,u,v)
    s=head+render(tree,False)+'    clip(max(light.r,max(light.g,light.b))-0.000001);\n    return float4(light,0.0);\n}\n'
    assert s.count('light += galaxy(')==128 and len(s)<70000
    (P/'EDDeepSkyCosmos'/f'bank_{bank}_real.hlsl').write_text(s)
    print(f'Real bank {bank}: {len(s)} bytes; coverage verified.')
