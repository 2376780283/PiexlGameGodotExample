"""Build only ATRIUM 02 as editable nodes; never rebuild or patch POOL 01."""
from pathlib import Path
import math

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'src/levels/atrium/level.tscn'

def build():
    resources, nodes = [], []
    count = 0
    def vec(v):
        return 'Vector3(' + ', '.join(f'{x:.6f}' for x in v) + ')'
    def node(name, kind, parent='.', props=(), group=None):
        groups = f' groups=["{group}"]' if group else ''
        nodes.append(f'[node name="{name}" type="{kind}" parent="{parent}"{groups}]\n' + '\n'.join(props) + '\n')
    def box(name, pos, size, mat='Ivory', parent='Architecture', collision=True, rot=None):
        nonlocal count
        count += 1
        rid = f'B{count}'
        resources.append(f'[sub_resource type="BoxMesh" id="{rid}"]\nsize = {vec(size)}\nmaterial = SubResource("{mat}")\n')
        props = ['position = ' + vec(pos)]
        if rot:
            props.append('rotation = ' + vec(rot))
        if collision:
            resources.append(f'[sub_resource type="BoxShape3D" id="S{count}"]\nsize = {vec(size)}\n')
            node(name, 'StaticBody3D', parent, props)
            node('Mesh', 'MeshInstance3D', parent+'/'+name, [f'mesh = SubResource("{rid}")'])
            node('Collision', 'CollisionShape3D', parent+'/'+name, [f'shape = SubResource("S{count}")'])
        else:
            node(name, 'MeshInstance3D', parent, props+[f'mesh = SubResource("{rid}")', 'cast_shadow = 0'])
    def sign(name, pos, text, yaw=0, scale=.006):
        node(name, 'Label3D', 'Signs', ['position = '+vec(pos), f'rotation_degrees = Vector3(0, {yaw}, 0)',
            f'text = "{text}"', 'font = ExtResource("font")', 'font_size = 64', f'pixel_size = {scale}',
            'modulate = Color(0.19, 0.35, 0.36, 1)', 'outline_size = 0'])
    def arch(name, pos, yaw=0, radius=1.8):
        node(name, 'Node3D', 'Architecture', ['position = '+vec(pos), 'rotation = '+vec((0,yaw,0))])
        parent='Architecture/'+name
        for s in [-1,1]:
            box('PierL' if s<0 else 'PierR', (s*(radius+.18),1.35,0),(.36,2.7,.45),parent=parent)
        for i in range(12):
            a=math.pi*(i+.5)/12
            box(f'Arc{i}',(radius*math.cos(a),2.7+radius*math.sin(a),0),(radius*math.pi/12+.025,.28,.45),parent=parent,collision=False,rot=(0,0,a+math.pi/2))
    def console(name,pos,script,title,action='使用',destination=None):
        props=['position = '+vec(pos),f'script = ExtResource("{script}")',f'item_name = "{title}"',f'interact_text = "{action}"','is_single_shot = false']
        if destination:
            props.append(f'destination = "res://{destination}"')
        node(name,'StaticBody3D',props=props)
        node('Mesh','MeshInstance3D',name,['mesh = SubResource("ConsoleMesh")'])
        node('Collision','CollisionShape3D',name,['shape = SubResource("ConsoleShape")'])
        box(name+'Base',(pos[0],pos[1]-.65,pos[2]),(.64,1,.64),'Stone')
    # Preserve an existing scene UID.
    import re
    old_header = TARGET.read_text().splitlines()[0] if TARGET.exists() else ''
    uid = re.search(r'uid="[^"]+"', old_header)
    header=['[gd_scene format=3' + (' ' + uid[0] if uid else '') + ']', '']
    for kind,path,rid in [('Script','src/levels/main/level.gd','level'),('PackedScene','src/actors/player/player.tscn','player'),('PackedScene','src/actors/player/camera/camera_rig.tscn','camera'),('Shader','src/levels/main/pool_tiles.gdshader','tiles'),('Script','src/levels/level_portal.gd','portal'),('Script','src/levels/atrium/sky_switch.gd','switch'),('Script','src/levels/atrium/finish_marker.gd','finish'),('FontFile','assets/fonts/WenJinMinchoP2-Regular.ttf','font')]:
        header.append(f'[ext_resource type="{kind}" path="res://{path}" id="{rid}"]')
    for name,color,grout,tile in [('Ivory',(.855,.867,.816,1),(.65,.70,.65,1),.45),('Sage',(.45,.59,.55,1),(.32,.45,.43,1),.3),('Teal',(.19,.35,.36,1),(.15,.27,.28,1),.24)]:
        resources.append(f'[sub_resource type="ShaderMaterial" id="{name}"]\nshader = ExtResource("tiles")\nshader_parameter/tile_color = Color{color}\nshader_parameter/grout_color = Color{grout}\nshader_parameter/tile_size = {tile}\n')
    for name,color,rough in [('Stone',(.73,.75,.68,1),.88),('Glass',(.66,.79,.73,1),.65),('Leaf',(.19,.35,.25,1),.9),('LeafLight',(.37,.49,.31,1),.9),('Bark',(.30,.29,.21,1),.95),('Soil',(.19,.23,.18,1),1),('Water',(.23,.49,.46,1),.12)]:
        resources.append(f'[sub_resource type="StandardMaterial3D" id="{name}"]\nalbedo_color = Color{color}\nroughness = {rough}\n')
    resources.extend([
        '[sub_resource type="StandardMaterial3D" id="Glow"]\nshading_mode = 0\nalbedo_color = Color(1, 0.85, 0.58, 1)\nemission_enabled = true\nemission = Color(1, 0.77, 0.43, 1)\nemission_energy_multiplier = 1.2\n',
        '[sub_resource type="BoxMesh" id="ConsoleMesh"]\nsize = Vector3(0.58, 0.32, 0.5)\nmaterial = SubResource("Teal")\n',
        '[sub_resource type="BoxShape3D" id="ConsoleShape"]\nsize = Vector3(0.58, 0.32, 0.5)\n',
        '[sub_resource type="ProceduralSkyMaterial" id="SkyMat"]\nsky_top_color = Color(0.42, 0.62, 0.65, 1)\nsky_horizon_color = Color(0.82, 0.86, 0.77, 1)\nground_horizon_color = Color(0.82, 0.86, 0.77, 1)\n',
        '[sub_resource type="Sky" id="Sky"]\nsky_material = SubResource("SkyMat")\n',
        '[sub_resource type="Environment" id="Env"]\nbackground_mode = 2\nsky = SubResource("Sky")\nambient_light_source = 3\nambient_light_color = Color(0.72, 0.85, 0.78, 1)\nambient_light_energy = 0.65\ntonemap_mode = 2\nfog_enabled = true\nfog_light_color = Color(0.73, 0.82, 0.74, 1)\nfog_density = 0.004\n',
        '[sub_resource type="SphereMesh" id="Canopy"]\nmaterial = SubResource("Leaf")\nradius = 1\nheight = 2\nradial_segments = 12\nrings = 6\n',
        '[sub_resource type="SphereMesh" id="CanopyLight"]\nmaterial = SubResource("LeafLight")\nradius = 1\nheight = 2\nradial_segments = 12\nrings = 6\n'])
    nodes.append('[node name="Atrium" type="Node3D"]\nscript = ExtResource("level")\n')
    for name in ['Architecture','Plants','Signs']:
        node(name,'Node3D')
    node('Environment','WorldEnvironment',props=['environment = SubResource("Env")'])
    node('Daylight','DirectionalLight3D',props=['rotation_degrees = Vector3(-68, -20, 0)','light_color = Color(0.882, 0.957, 0.929, 1)','light_energy = 0.95','shadow_enabled = true','directional_shadow_max_distance = 60.0'],group='atrium_daylight')
    # Ground rooms. Individual floors leave the north ascent as a continuous ramp.
    for name,pos,size in [('Lobby',(0,-.2,24),(8,.4,8)),('EntryLink',(0,-.2,19),(5,.4,2)),('Court',(0,-.2,6),(24,.4,24)),('EastLink',(12.75,-.2,14),(1.5,.4,4)),('EastWalk',(16,-.2,2),(5,.4,28)),('RampLanding',(15.25,-.2,-14),(6.5,.4,5)),('QuietRoom',(-16,-.2,5),(6,.4,10))]:
        box(name,pos,size)
    # Lobby threshold and split north wall preserve a 5 m opening.
    for s in [-1,1]:
        box(f'LobbySide{s}',(s*4.2,1.6,24),(.4,3.2,8.4))
        box(f'CourtSouth{s}',(s*7.25,3,18.2),(9.5,6,.4))
    for side in [-1,1]:
        box(f'EntryLinkSide{side}',(side*2.65,1.6,19),(.3,3.2,2))
    box('LobbyBack',(0,1.6,28.2),(8.8,3.2,.4))
    box('LobbyRoof',(0,3.4,24),(8.8,.3,8.4),'Stone')
    box('CourtNorth',(0,.6,-6.2),(24.8,1.2,.4))
    # East wall: only the southern opening connects to the long side gallery.
    box('CourtEastLong',(12.2,4,3),(.4,8,18))
    box('CourtEastShort',(12.2,4,17),(.4,8,2))
    # West room has two doorways, with small bridges to the ring walk.
    for i,(z,length) in enumerate([(-3,6),(5,2),(14,8)]):
        box(f'CourtWest{i}',(-12.2,4,z),(.4,8,length))
    for z in [2,8]:
        box(f'QuietLink{z}',(-12.75,-.2,z),(1.5,.4,4))
    box('QuietWest',(-19.2,1.7,5),(.4,3.4,10.4))
    for z in [-.2,10.2]:
        box(f'QuietEnd{z}',(-16,1.7,z),(6.8,3.4,.4))
    box('QuietRoof',(-16,3.6,5),(6.8,.3,10.8),'Stone')
    box('QuietBench',(-17.8,.4,5),(1,.8,3),'Sage')
    # Opaque frosted clerestory avoids stacked transparency on Mobile.
    for s in [-1,1]:
        box(f'RoofSide{s}',(s*9,8.1,6),(6.4,.3,24.8),'Stone')
    for z in [-5,0,5,10,15]:
        box(f'SkyRib{z}',(0,8.2,z),(12,.35,.22),'Sage')
    for x in [-6,6]:
        box(f'Clerestory{x}',(x,7,6),(.12,2,24),'Glass',collision=False)
    for z in [-2,5,14]:
        for s in [-1,1]:
            arch(f'CourtArch{s}_{z}',(s*9,0,z),math.pi/2,1.6)
    arch('EntryArch',(0,0,19),radius=2.05)
    # Central planted island; 3 m+ dry circulation around the shallow channels.
    box('TreeIsland',(0,.35,6),(7,.7,10),'Sage')
    box('IslandSoil',(0,.72,6),(6.5,.06,9.5),'Soil',collision=False)
    for x in [-4.2,4.2]:
        box(f'ChannelBed{x}',(x,.025,6),(1.2,.05,12),'Teal',collision=False)
        box(f'ChannelWater{x}',(x,.08,6),(1.16,.025,11.96),'Water',collision=False)
        for side in [-1,1]:
            box(f'ChannelRim{x}_{side}',(x+side*.66,.10,6),(.12,.20,12.2),'Teal')
    # Three groups of opaque low-poly foliage with physical planter boundaries.
    for i,(x,z,h) in enumerate([(-1.7,4,4.8),(1.3,8,5.8),(18.0,6,2.3)]):
        base=.75 if i<2 else .65
        if i==2:
            box('GalleryPlanter',(x,.3,z),(.6,.6,2.5),'Sage')
        box(f'Trunk{i}',(x,base+h/2,z),(.28,h,.28),'Bark',parent='Plants',collision=False)
        for j in range(5):
            a=j*math.tau/5+i
            node(f'Leaves{i}_{j}','MeshInstance3D','Plants',['position = '+vec((x+math.cos(a)*(.9 if i<2 else .15),base+h-.3+j*.13,z+math.sin(a)*(.9 if i<2 else .4))), 'scale = '+vec((1.6 if i<2 else .3,.75 if i<2 else .4,1.3 if i<2 else .65)), f'mesh = SubResource("{"CanopyLight" if j%2 else "Canopy"}")'])
    # Long east gallery, turns into the north ascent.
    box('GalleryEast',(18.7,1.8,1),(.4,3.6,31),'Sage')
    box('GalleryWest',(13.3,1.8,0),(.4,3.6,24),'Glass')
    box('GallerySouth',(16,1.8,16.2),(5.4,3.6,.4))
    box('GalleryRoof',(16,3.8,1),(5.8,.25,31),'Stone')
    for z in [-9,-3,3,9]:
        box(f'GalleryMullion{z}',(18.45,1.8,z),(.15,3.6,.15),'Teal',collision=False)
        box(f'GalleryPane{z}',(18.43,2,z),( .08,2.6,4.8),'Glass',collision=False)
    # Ramp top follows y=(12-x)*2.4/14. Center offset accounts for slab thickness.
    angle=math.atan2(2.4,14)
    length=math.hypot(14,2.4)
    box('NorthRamp',(5,1.2-.15/math.cos(angle),-14),(length,.3,5),'Ivory',rot=(0,0,-angle))
    box('Lookout',(-7.5,2.2,-14),(11,.4,8))
    box('ExitGallery',(-16,2.2,-21),(6,.4,12))
    # Top landing overlaps platform and exit gallery; no steps or jump required.
    # Rail lower faces overlap the slab, closing the gap along both edges.
    for z in [-16.40,-11.60]:
        box(f'RampRail{z}',(5,1.2+.65/math.cos(angle),z),(length,1.4,.20),'Teal',rot=(0,0,-angle))
    box('RampNorthWall',(6.75,3.6,-17),(24,.4,.4),'Stone',collision=False)
    box('LandingEast',(18.7,1.3,-14.5),(.4,2.6,4.6),'Sage')
    box('LandingSouthRail',(12.75,.65,-11.6),(1.5,1.4,.2),'Teal')
    box('LandingNorth',(15.3,1.3,-16.7),(6.8,2.6,.35),'Sage')
    for x in [-19.2,-12.8]:
        box(f'ExitWall{x}',(x,4.2,-23),(.4,3.6,8.4))
    box('ExitWestApproach',(-19.1,3.05,-17),(.2,1.4,4),'Teal')
    box('ExitEastApproach',(-12.9,3.05,-18.5),(.2,1.4,1),'Teal')
    box('ExitBack',(-16,4.2,-27.2),(6.8,3.6,.4))
    box('ExitRoof',(-16,6.2,-21),(6.8,.3,12.4),'Stone')
    box('ExitGlow',(-16,4.2,-26.96),(3.4,3.6,.04),'Glow',collision=False)
    # Platform boundary leaves its east ramp and southwest exit opening clear.
    box('LookoutSouthRail',(-7.5,3.05,-10.1),(11,1.4,.2),'Teal')
    box('LookoutNorthRail',(-7.5,3.05,-17.9),(11,1.4,.2),'Teal')
    box('LookoutWestRail',(-12.9,3.05,-12.5),(.2,1.4,5),'Teal')
    for z in [-17.25,-10.75]:
        box(f'LookoutEastRail{z}',(-2.1,3.05,z),(.2,1.4,1.5),'Teal')
    box('ExitSouthRail',(-16,3.05,-15.1),(6,1.4,.2),'Teal')
    box('LookoutBench',(-7,2.8,-16.3),(3,.8,.8),'Sage')
    console('ReturnPortal',(2.5,1.15,26),'portal','静水回廊 / POOL 01','返回','src/levels/main/level.tscn')
    console('SkySwitch',(-8.5,3.55,-12),'switch','天井 · 晨光','切换')
    console('Finish',(-16,3.55,-25.7),'finish','回声温室 · 终点','抵达')
    for name,pos,text,yaw in [('Welcome',(0,2.3,27.96),'回 声 温 室\\nATRIUM  /  02',180),('Route',(8,2.1,17.95),'东侧雾廊 →\\n天井观景台',0),('RampSign',(18.44,2,-13),'← 缓坡 / 天井',-90),('QuietSign',(-18.96,2.2,5),'静 室 / STILL ROOM',90),('ExitSign',(-16,5.3,-26.9),'回 声 已 抵 达',0)]:
        sign(name,pos,text,yaw)
    for i,pos in enumerate([(0,2.5,24),(16,2.5,-7),(-16,4.5,-24)]):
        node(f'Fill{i}','OmniLight3D',props=['position = '+vec(pos),'light_color = Color(1, 0.83, 0.59, 1)','light_energy = 0.7','omni_range = 8.0','shadow_enabled = false'])
    nodes.append('[node name="Player" parent="." instance=ExtResource("player")]\nposition = Vector3(0, 0.15, 24)\n')
    nodes.append('[node name="CameraRig" parent="." node_paths=PackedStringArray("player") instance=ExtResource("camera")]\nposition = Vector3(0, 1.5, 24)\nplayer = NodePath("../Player")\n')
    nodes.append('[node name="SpringArm3D" parent="CameraRig" index="0"]\nrotation = Vector3(-0.087266, 0, 0)\n')
    nodes.append('[editable path="CameraRig"]\n')
    TARGET.write_text('\n'.join(header+resources+nodes))
    print(f'Built ATRIUM 02: {len(nodes)} nodes, {count} architectural pieces')

if __name__ == '__main__':
    build()
