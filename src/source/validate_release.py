"""Offline release-candidate validation (not a Windows/Elite runtime test)."""
from pathlib import Path
import json,hashlib,re,itertools,struct,math
P=Path(__file__).parent.parent
pay=P/'EDDeepSkyCosmos'
base=P.parent/'cosmos_banked'
smudge=P.parent/'cosmos_smudge_update'
manifest=json.loads((P/'payload-manifest.json').read_text())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
assert {f.name:sha(f) for f in pay.iterdir()}==manifest['files']
for n in ('real_scale.hlsl','showcase.hlsl','survey_atlas.dds','bank_2.hlsl','bank_3.hlsl','bank_4.hlsl','bank_2.dds','bank_3.dds','bank_4.dds'):
    assert sha(pay/n)==sha(base/'payload'/n),n
for n in ('smudge_showcase.hlsl','smudge_data.dds'):
    assert sha(pay/n)==sha(smudge/'payload'/n),n
gals=json.loads((P/'catalogue.json').read_text())['galaxies']
sm=json.loads((P/'smudge_catalogue.json').read_text())['galaxies']
assert len(gals)==512 and len(sm)==1000 and len({g['name'] for g in gals+sm})==1512
legacy=json.loads((P/'legacy-manifest.json').read_text())
assert legacy['base']=={n:sha(base/'payload'/n) for n in legacy['base']}
assert all(h==(legacy['base'][n] if n not in json.loads((smudge/'manifest.json').read_text())['patch'] else sha(smudge/'payload'/n)) for n,h in legacy['smudge'].items())
ini=(pay/'DeepSkyCatalogue.ini').read_text()
sections={};cur=None
for line in ini.splitlines():
    l=line.strip()
    if not l or l.startswith(';'):continue
    if l.startswith('['):
        cur=l[1:-1];assert cur not in sections;sections[cur]=[]
    else:sections[cur].append(l)
assert len([n for n in sections if n.startswith('Key')])==4
assert [l for l in sections['Constants'] if l.startswith('global persist')]==[
    'global persist $edds_enabled = 1','global persist $edds_scale = 1','global persist $edds_tier = 3']
assert ini.count('hash = 5c48a94ae73b9158')==1
assets=set()
for k,lines in sections.items():
    if k.startswith('CustomShader'):
        assert sum(l.startswith('ps = ') for l in lines)==1
        assert 'draw = from_caller' in lines
        assert sum(l.startswith('post ps-t100 = reference ') for l in lines)==1
        shader=next(l[5:] for l in lines if l.startswith('ps = '))
        assets.add(shader);s=(pay/shader).read_text()
        assert len(s)<70000 and s.count('register(t100)')==1 and s.count('{')==s.count('}')
        if 'smudge' not in shader:assert s.count('light += galaxy(')==128
    elif k.startswith('Resource'):
        for l in lines:
            if l.startswith('filename = '):assets.add(l[len('filename = '):])
assert assets==set(manifest['files'])-{'DeepSkyCatalogue.ini'}
assert len([n for n in sections if n.startswith('CustomShader')])==10
# Verify each new real bank uses the actual catalogue TAN scale and original tile.
for b in (2,3,4):
    text=(pay/f'bank_{b}_real.hlsl').read_text()
    for g in gals[(b-1)*128:b*128]:
        line=re.search(r'// '+re.escape(g['name'])+r'\n\s*light \+= galaxy\(([^\n]+)\);',text)
        assert line,g['name']
        m=re.search(r',([0-9.]+),([0-9.]+),int2\((\d+),(\d+)\),([0-9.]+)$',line.group(1))
        assert m
        expect=math.tan(math.radians(g['fov_deg']/2))
        assert abs(float(m[1])-expect)<1e-10
        assert (int(m[3]),int(m[4]))==(g['bank_tile_col'],g['bank_tile_row'])
# Tiny interpreter for the precise subset of INI commands used, with state checks.
def run(name,st,draws):
    lines=sections[name]
    stack=[]
    def active():return all(frame[0] for frame in stack)
    def cond(s):
        m=re.fullmatch(r'\$(\w+)\s*(==|>=)\s*(\d+)',s);assert m,s
        return st[m[1]]==int(m[3]) if m[2]=='==' else st[m[1]]>=int(m[3])
    for l in lines:
        if l.startswith('if '):
            ok=active() and cond(l[3:])
            stack.append([ok,ok])
        elif l.startswith('else if '):
            prev=stack.pop();ok=active() and not prev[1] and cond(l[8:])
            stack.append([ok,prev[1] or ok])
        elif l=='else':
            prev=stack.pop();ok=active() and not prev[1];stack.append([ok,True])
        elif l=='endif':stack.pop()
        elif active():
            m=re.fullmatch(r'\$(\w+)\s*=\s*(\d+)',l)
            if m:st[m[1]]=int(m[2])
            elif l.startswith('run = '):
                target=l[6:]
                assert target in sections
                if target.startswith('CustomShader'):draws.append(target)
                else:run(target,st,draws)
            else:raise AssertionError(l)
    assert not stack
keys={4:'CommandListEDDSReal',5:'CommandListEDDSShowcase',6:'CommandListEDDSDensity',7:'CommandListEDDSOff'}
def render(st):
    draws=[];run('CommandListEDDSAfterNative',st,draws);return draws
def expected(st):
    if not st['edds_enabled']:return []
    mode='Real' if st['edds_scale']==0 else 'Show'
    t=st['edds_tier']
    return [f'CustomShaderEDDS{mode}{b}' for b in range(1,(1 if t==1 else 2 if t==2 else 4)+1)]+([f'CustomShaderEDDSSmudge{mode}'] if t==4 else [])
for enabled,scale,tier in itertools.product((0,1),(0,1),range(1,5)):
    st={'edds_enabled':enabled,'edds_scale':scale,'edds_tier':tier}
    assert render(st)==expected(st)
    for k,target in keys.items():
        new=dict(st);run(target,new,[])
        assert render(new)==expected(new)
        if k==4:assert new==dict(st,edds_enabled=1,edds_scale=0)
        if k==5:assert new==dict(st,edds_enabled=1,edds_scale=1)
        if k==6:assert new==dict(st,edds_enabled=1,edds_tier=tier%4+1)
        if k==7:assert new==dict(st,edds_enabled=0)
        assert render(json.loads(json.dumps(new)))==render(new)
report={'galaxy_counts':[128,256,512,1512],'photo_targets':512,'smudge_targets':1000,
        'texture_bytes':sum(f.stat().st_size for f in pay.glob('*.dds')),
        'maximum_shader_bytes':max(f.stat().st_size for f in pay.glob('*.hlsl')),
        'checks':['all payload hashes','all previously proven 512 photo and smudge assets byte-identical','all real-scale bank positions/scales and tile indices','16 control states and 64 key transitions (modelled)','all shader and texture references resolve','legacy hashes match previous packages'],
        'not_tested':['Windows PowerShell setup execution and compiler','live Elite startup with 10 small shader variants','actual persistence across game restart','live real-size and all-density VR test','compatibility with setups other than tested hook']}
(P/'VALIDATION.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
