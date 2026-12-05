"""Read-only route/box checks; not a Godot physics or camera test."""
from pathlib import Path
import math
import re
ROOT = Path(__file__).resolve().parents[1]
I = ((1,0,0),(0,1,0),(0,0,1))
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def transpose(m): return tuple(zip(*m))
def mul(m,v): return tuple(dot(row,v) for row in m)
def product(a,b): return tuple(tuple(dot(row,col) for col in transpose(b)) for row in a)
def vector(text,key,default=(0,0,0)):
    m=re.search(r'^'+key+r' = Vector3\(([^)]+)\)',text,re.M)
    return tuple(map(float,m[1].split(','))) if m else default
def rotation(v):
    x,y,z=v
    cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z)
    return product(product(((cy,0,sy),(0,1,0),(-sy,0,cy)),((1,0,0),(0,cx,-sx),(0,sx,cx))),((cz,-sz,0),(sz,cz,0),(0,0,1)))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def overlaps(center,half,body):
    _,pos,basis,size=body
    axes=transpose(basis)
    delta=tuple(a-b for a,b in zip(pos,center))
    for axis in (*I,*axes,*(cross(a,b) for a in I for b in axes)):
        if dot(axis,axis)<1e-12: continue
        reach=sum(abs(dot(axis,a))*h for a,h in zip(I,half))+sum(abs(dot(axis,a))*s/2 for a,s in zip(axes,size))
        if abs(dot(delta,axis))>=reach-1e-6: return False
    return True
def supports(point,body):
    _,pos,basis,size=body
    local=mul(transpose(basis),tuple(a-b for a,b in zip(point,pos)))
    return transpose(basis)[1][1]>.7 and abs(local[1]-size[1]/2)<.035 and abs(local[0])<=size[0]/2+.001 and abs(local[2])<=size[2]/2+.001

def check():
    text=(ROOT/'src/levels/atrium/level.tscn').read_text()
    shapes,transforms,solids={}, {'.':((0,0,0),I)}, []
    paths={'.'}
    for section in re.split(r'(?=^\[)',text,flags=re.M):
        shape=re.match(r'\[sub_resource type="BoxShape3D" id="([^"]+)"',section)
        if shape: shapes[shape[1]]=vector(section,'size')
        header=re.match(r'\[node name="([^"]+)"([^\n]*)',section)
        if not header: continue
        name,tail=header.groups()
        parent=re.search(r'parent="([^"]+)"',tail)
        if not parent: continue
        parent=parent[1]
        assert parent in paths, f'Missing parent: {parent}'
        path=name if parent=='.' else parent+'/'+name
        assert path not in paths, f'Duplicate path: {path}'
        paths.add(path)
        pos,basis=transforms[parent]
        rot=vector(section,'rotation')
        if 'rotation_degrees = ' in section: rot=tuple(math.radians(x) for x in vector(section,'rotation_degrees'))
        transforms[path]=(tuple(a+b for a,b in zip(pos,mul(basis,vector(section,'position')))),product(basis,rotation(rot)))
        if 'type="CollisionShape3D"' in tail:
            sid=re.search(r'shape = SubResource\("([^"]+)"\)',section)
            assert sid and sid[1] in shapes, f'Unsupported collider: {path}'
            solids.append((parent,*transforms[path],shapes[sid[1]]))
    routes={
        'main':[(0,24,0),(0,15,0),(7,15,0),(7,14,0),(15.5,14,0),(15.5,-14,0),(12,-14,0),(-2,-14,2.4),(-10,-14,2.4),(-10,-16,2.4),(-16,-16,2.4),(-16,-24,2.4)],
        'quiet loop':[(0,15,0),(-7,15,0),(-7,6,0),(-11,6,0),(-11,8,0),(-16,8,0),(-16,2,0),(-7,2,0),(-7,15,0)],
        'sky switch':[(-10,-14,2.4),(-8.5,-14,2.4)],
        'return console':[(0,24,0),(1.5,25,0)]}
    # Direct approaches must be clear; do not route the check around door pillars.
    routes['quiet direct north']=[(-7,8,0),(-16,8,0)]
    routes['quiet direct south']=[(-7,2,0),(-16,2,0)]
    # Sweep several parallel lines across bridges, gallery and ramp.
    for dz in [-1.0,0,1.0]:
        routes[f'east doorway {dz}']=[(10,14+dz,0),(16,14+dz,0)]
        routes[f'quiet doorway {dz}']=[(-10,8+dz,0),(-16,8+dz,0)]
        routes[f'ramp lane {dz}']=[(12,-14+dz,0),(-2,-14+dz,2.4),(-10,-14+dz,2.4)]
    for dx in [-1.2,1.2]:
        routes[f'entry lane {dx}']=[(dx,24,0),(dx,15,0)]
        routes[f'east gallery lane {dx}']=[(16+dx,14,0),(16+dx,-14,0)]
    total=0
    for label,route in routes.items():
        tested=0
        for start,end in zip(route,route[1:]):
            steps=max(1,math.ceil(math.dist(start,end)/.12))
            for i in range(steps+1):
                x,z,y=(a+(b-a)*i/steps for a,b in zip(start,end))
                point=(x,y,z)
                assert any(supports(point,b) for b in solids), f'{label}: unsupported {point}'
                for b in solids:
                    assert not overlaps((x,y+.95,z),(.4,.85,.4),b), f'{label}: blocked at {point} by {b[0]}'
                tested+=1
        total+=tested
        print(f'{label}: {tested} supported samples, no box blockers')
    # A standing body crossing these exposed edges must meet a visible collider.
    boundary_probes=[('entry west',(-2.65,.95,19)),('entry east',(2.65,.95,19)),
        ('landing south',(12.75,.95,-11.6)),('exit west',(-19.1,3.35,-17)),
        ('exit east',(-12.9,3.35,-18.5)),('lookout south',(-7.5,3.35,-10.1)),
        ('lookout north',(-7.5,3.35,-17.9)),('exit south',(-16,3.35,-15.1))]
    for x in [11,8,5,2,-1]:
        y=(12-x)*2.4/14
        for z in [-16.4,-11.6]:
            boundary_probes.append((f'ramp edge {x} {z}',(x,y+.95,z)))
    for label,center in boundary_probes:
        assert any(overlaps(center,(.4,.85,.4),b) for b in solids), f'Unprotected boundary: {label}'
    print(f'{len(boundary_probes)} standing-body boundary probes blocked')
    print(f'Total: {total} samples using 0.8 m wide, 1.8 m tall conservative box (0.1 m sole tolerance)')
    print(f'{len(paths)} node paths valid; {len(solids)} box colliders checked including inherited rotations')
    print(f'Ramp: 14 m run, 2.4 m rise, {math.degrees(math.atan2(2.4,14)):.2f} degrees')
    print('Selected centerlines only; engine physics, camera and interaction require play tests.')
if __name__=='__main__': check()
