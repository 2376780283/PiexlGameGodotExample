"""Rebuild the editable pool scene. Run from any directory; no Godot required."""
from pathlib import Path
import math
import re

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / 'src/levels/main'

def build():
    water = (ROOT / 'addons/boujie_water_shader/prefabs/deep_ocean_material.tres').read_text()
    water = re.sub(r' uid="uid://[^"]+"', '', water)
    params = {
        'albedo': 'Color(0.20, 0.64, 0.61, 0.14)',
        'albedo_fresnel': 'Color(0.65, 0.86, 0.81, 0.55)',
        'roughness': '0.13', 'specular': '0.5', 'refraction': '0.018',
        'near_fade_min': '0.02', 'near_fade_max': '0.08',
        'distance_fade_min': '150.0', 'distance_fade_max': '200.0',
        'color_deep': 'Color(0.04, 0.28, 0.30, 1)',
        'color_shallow': 'Color(0.3, 0.75, 0.68, 0)',
        'beers_law': '0.65', 'depth_offset': '0.0',
        'albedo_snell': 'Color(0.06, 0.29, 0.32, 1)',
        'WaveCount': '2', 'WaveSteepnesses': 'PackedFloat32Array(0.12, 0.08)',
        'WaveAmplitudes': 'PackedFloat32Array(0.012, 0.008)',
        'WaveDirectionsDegrees': 'PackedFloat32Array(20, 115)',
        'WaveFrequencies': 'PackedFloat32Array(1.8, 2.6)',
        'WaveSpeeds': 'PackedFloat32Array(0.22, 0.16)',
        'WavePhases': 'PackedFloat32Array(0, 45)',
        'FoamWaveCount': '1', 'FoamWaveSteepnesses': 'PackedFloat32Array(0.01)',
        'FoamWaveAmplitudes': 'PackedFloat32Array(0.001)',
        'FoamWaveDirectionsDegrees': 'PackedFloat32Array(0)',
        'FoamWaveFrequencies': 'PackedFloat32Array(0.3)',
        'FoamWaveSpeeds': 'PackedFloat32Array(0.1)',
        'FoamWavePhases': 'PackedFloat32Array(0)',
        'shore_start_blend': '0.0', 'shore_end_blend': '0.04',
        'UVWaveSpeeds': 'PackedFloat32Array(0.12, 0.08)',
        'UVWaveAmplitudes': 'PackedFloat32Array(0.06, 0.04)',
        'uv_tri_scale': 'Vector3(0.18, 0.18, 0.18)',
    }
    for key, value in params.items():
        water = re.sub(r'^shader_parameter/' + key + r' = .*$',
                       'shader_parameter/' + key + ' = ' + value, water, flags=re.M)
    (BASE / 'pool_water.tres').write_text(water)
    lines = ['[gd_scene format=3 uid="uid://tqv88jg5rp40"]', '']
    for kind, path, rid in [
        ('Script', 'src/levels/main/level.gd', '1'),
        ('PackedScene', 'src/actors/player/player.tscn', '2'),
        ('PackedScene', 'src/actors/player/camera/camera_rig.tscn', '3'),
        ('Shader', 'src/levels/main/pool_tiles.gdshader', '4'),
        ('Material', 'src/levels/main/pool_water.tres', '5'),
        ('Script', 'src/levels/main/pool_light_switch.gd', '6'),
        ('FontFile', 'assets/fonts/WenJinMinchoP2-Regular.ttf', '7'),
    ]:
        lines.append(f'[ext_resource type="{kind}" path="res://{path}" id="{rid}"]')
    resources, nodes = [], []
    index = 0

    def vec(values):
        return 'Vector3(' + ', '.join(f'{v:.5f}' for v in values) + ')'

    def node(name, kind, parent='.', props=(), group=None):
        header = f'[node name="{name}" type="{kind}" parent="{parent}"'
        if group:
            header += f' groups=["{group}"]'
        nodes.append(header + ']\n' + '\n'.join(props) + '\n')

    def box(name, pos, size, mat='Ivory', parent='Architecture', collision=True, rot=None):
        nonlocal index
        index += 1
        rid = f'Box{index}'
        resources.append(f'[sub_resource type="BoxMesh" id="{rid}"]\nsize = {vec(size)}\nmaterial = SubResource("{mat}")\n')
        props = ['position = ' + vec(pos)]
        if rot:
            props.append('rotation = ' + vec(rot))
        if collision:
            resources.append(f'[sub_resource type="BoxShape3D" id="Shape{index}"]\nsize = {vec(size)}\n')
            node(name, 'StaticBody3D', parent, props)
            node('Mesh', 'MeshInstance3D', parent + '/' + name, [f'mesh = SubResource("{rid}")'])
            node('Collision', 'CollisionShape3D', parent + '/' + name, [f'shape = SubResource("Shape{index}")'])
        else:
            node(name, 'MeshInstance3D', parent, props + [f'mesh = SubResource("{rid}")'])

    def arch(name, pos, yaw=0, radius=2.15):
        parent = 'Architecture/' + name
        node(name, 'Node3D', 'Architecture', ['position = ' + vec(pos), 'rotation = ' + vec((0, yaw, 0))])
        for side in [-1, 1]:
            box('PierL' if side < 0 else 'PierR', (side * (radius + .18), 1.35, 0), (.48, 2.7, .65), parent=parent)
        for i in range(16):
            angle = math.pi * (i + .5) / 16
            box(f'Arch{i:02}', (radius * math.cos(angle), 2.7 + radius * math.sin(angle), 0),
                (radius * math.pi / 16 + .035, .34, .65), parent=parent, collision=False, rot=(0, 0, angle + math.pi / 2))

    for name, color, grout, tile_size in [
        ('Ivory', (.86, .88, .79, 1), (.64, .71, .66, 1), .4),
        ('Pool', (.53, .79, .75, 1), (.34, .58, .56, 1), .24),
        ('Border', (.21, .43, .46, 1), (.17, .32, .34, 1), .2),
    ]:
        resources.append(f'[sub_resource type="ShaderMaterial" id="{name}"]\nshader = ExtResource("4")\nshader_parameter/tile_color = Color{color}\nshader_parameter/grout_color = Color{grout}\nshader_parameter/tile_size = {tile_size}\n')
    resources.extend([
        '[sub_resource type="StandardMaterial3D" id="Plaster"]\nalbedo_color = Color(0.88, 0.85, 0.75, 1)\nroughness = 0.88\n',
        '[sub_resource type="StandardMaterial3D" id="Glow"]\nshading_mode = 0\nalbedo_color = Color(1, 0.9, 0.68, 1)\nemission_enabled = true\nemission = Color(1, 0.87, 0.63, 1)\nemission_energy_multiplier = 1.4\n',
        '[sub_resource type="StandardMaterial3D" id="Metal"]\nalbedo_color = Color(0.17, 0.3, 0.3, 1)\nmetallic = 0.7\nroughness = 0.28\n',
        '[sub_resource type="ProceduralSkyMaterial" id="SkyMaterial"]\nsky_top_color = Color(0.36, 0.61, 0.72, 1)\nsky_horizon_color = Color(0.85, 0.88, 0.79, 1)\nground_bottom_color = Color(0.31, 0.47, 0.46, 1)\nground_horizon_color = Color(0.85, 0.88, 0.79, 1)\n',
        '[sub_resource type="Sky" id="Sky"]\nsky_material = SubResource("SkyMaterial")\n',
        '[sub_resource type="Environment" id="Environment"]\nbackground_mode = 2\nsky = SubResource("Sky")\nambient_light_source = 3\nambient_light_color = Color(0.69, 0.84, 0.82, 1)\nambient_light_energy = 0.65\nreflected_light_source = 2\ntonemap_mode = 2\nfog_enabled = true\nfog_light_color = Color(0.72, 0.84, 0.80, 1)\nfog_light_energy = 0.65\nfog_density = 0.006\n',
        '[sub_resource type="PlaneMesh" id="WaterPlane"]\nmaterial = ExtResource("5")\nsize = Vector2(16, 34)\nsubdivide_width = 64\nsubdivide_depth = 128\n',
    ])
    nodes.append('[node name="Level" type="Node3D"]\nscript = ExtResource("1")\n')
    node('WorldEnvironment', 'WorldEnvironment', props=['environment = SubResource("Environment")'])
    node('Daylight', 'DirectionalLight3D', props=[
        'rotation_degrees = Vector3(-62, -28, 0)', 'light_color = Color(1, 0.94, 0.84, 1)',
        'light_energy = 1.15', 'shadow_enabled = true', 'directional_shadow_max_distance = 65.0'], group='pool_daylight')
    node('Architecture', 'Node3D')
    box('PoolBed', (0, -.95, 0), (16, .3, 34), 'Pool')
    for side in [-1, 1]:
        tag = 'West' if side < 0 else 'East'
        box(tag + 'Deck', (side * 11.5, -.3, 0), (7, .6, 50))
        box(tag + 'EndDeck', (0, -.3, side * 21), (16, .6, 8))
        # Inset the lining 2 cm from the deck side faces to prevent z-fighting.
        box(tag + 'PoolWall', (side * 8.10, -.44, 0), (.24, .88, 34), 'Pool')
        box(tag + 'Coping', (side * 8.18, .035, 0), (.42, .07, 34), 'Border')
        box(tag + 'OuterWall', (side * 15.2, 3.4, 0), (.4, 6.8, 50))
        box(tag + 'Ceiling', (side * 10.5, 6.65, 0), (9.4, .3, 50), 'Plaster')
        box(tag + 'SkyBorder', (side * 5.9, 6.75, 0), (.25, .5, 50), 'Plaster')
        for i, z in enumerate([-18, -12, -6, 0, 6, 12, 18]):
            arch(tag + f'Arcade{i}', (side * 10, 0, z), math.pi / 2)
        for i, z in enumerate([-15, -3, 9, 21]):
            box(tag + f'Bench{i}', (side * 13.5, .36, z), (1.15, .72, 3))
            box(tag + f'LightSlot{i}', (side * 14.97, 3.5, z), (.03, .12, 2.5), 'Glow', collision=False)
    box('NorthWall', (0, 3.4, -25.2), (30.8, 6.8, .4))
    box('SouthWall', (0, 3.4, 25.2), (30.8, 6.8, .4))
    for i, z in enumerate([-24, -16, -8, 0, 8, 16, 24]):
        box(f'SkylightRib{i}', (0, 6.8, z), (12, .35, .2), 'Plaster')
    # Visual treads use a continuous collision ramp for the existing walking controller.
    for end in [-1, 1]:
        for x in [-5.25, 5.25]:
            box(f'EndWall{index}', (x, -.44, end * 17.10), (5.5, .88, .24), 'Pool')
            box(f'EndTrim{index}', (x, .035, end * 17.18), (5.5, .07, .42), 'Border')
        for i in range(5):
            top = -.16 * i
            box(f'Stair{index}', (0, (top - .8) / 2, end * (16.7 - i * .6)), (5, .8 + top, .6), 'Pool', collision=False)
        points = []
        for x in [-2.5, 2.5]:
            points.extend([(x, -.9, end * 13.7), (x, -.9, end * 17),
                           (x, -.8, end * 13.7), (x, 0, end * 17)])
        packed = ', '.join(f'{v:.5f}' for point in points for v in point)
        rid = 'RampNorth' if end < 0 else 'RampSouth'
        resources.append(f'[sub_resource type="ConvexPolygonShape3D" id="{rid}"]\npoints = PackedVector3Array({packed})\n')
        node(rid, 'StaticBody3D', 'Architecture')
        node('Collision', 'CollisionShape3D', 'Architecture/' + rid,
             [f'shape = SubResource("{rid}")'])
    node('StillWater', 'MeshInstance3D', props=['position = Vector3(0, -0.23, 0)',
        'mesh = SubResource("WaterPlane")', 'cast_shadow = 0', 'extra_cull_margin = 0.1'])
    arch('FarPortal', (0, 0, -21.8), radius=2.4)
    for side in [-1, 1]:
        box(f'PortalWall{index}', (side * 8.8, 3.25, -21.8), (12.4, 6.5, .65))
    box('PortalHeader', (0, 5.95, -21.8), (5.2, 1.1, .65))
    box('WarmDoor', (0, 2.5, -24.95), (4.5, 5, .04), 'Glow', collision=False)
    node('PortalGlow', 'OmniLight3D', props=['position = Vector3(0, 3, -23.3)',
        'light_color = Color(1, 0.77, 0.48, 1)', 'light_energy = 2.0', 'omni_range = 8.0'])
    for i, z in enumerate([-12, 0, 12]):
        node(f'WaterBounce{i}', 'OmniLight3D', props=['position = ' + vec((0, 3, z)),
            'light_color = Color(0.49, 0.85, 0.81, 1)', 'light_energy = 0.5', 'omni_range = 12.0'])
    node('DaylightSwitch', 'StaticBody3D', props=['position = Vector3(3.2, 1.05, 21.5)',
        'script = ExtResource("6")', 'interact_text = "切换"', 'item_name = "天光 · 白昼"', 'is_single_shot = false'])
    box('Pedestal', (3.2, .45, 21.5), (.65, .9, .65))
    # Collision belongs to the interactable body itself so the interaction ray hits it.
    resources.append('[sub_resource type="BoxShape3D" id="SwitchShape"]\nsize = Vector3(0.5, 0.3, 0.45)\n')
    resources.append('[sub_resource type="BoxMesh" id="SwitchMesh"]\nsize = Vector3(0.5, 0.3, 0.45)\nmaterial = SubResource("Metal")\n')
    node('Mesh', 'MeshInstance3D', 'DaylightSwitch', ['mesh = SubResource("SwitchMesh")'])
    node('Collision', 'CollisionShape3D', 'DaylightSwitch', ['shape = SubResource("SwitchShape")'])
    node('Sign', 'Label3D', props=['position = Vector3(0, 3.4, 24.95)',
        'text = "静 水 回 廊\\nPOOL  /  01"', 'font = ExtResource("7")', 'font_size = 72',
        'pixel_size = 0.008', 'rotation_degrees = Vector3(0, 180, 0)', 'modulate = Color(0.21, 0.4, 0.4, 1)', 'outline_size = 0'])
    node('DepthSign', 'Label3D', props=['position = Vector3(-6, 0.012, 18.3)',
        'rotation_degrees = Vector3(-90, 0, 0)', 'text = "0.6 m"', 'font_size = 64',
        'pixel_size = 0.006', 'modulate = Color(0.2, 0.4, 0.4, 1)', 'outline_size = 0'])
    nodes.append('[node name="Player" parent="." instance=ExtResource("2")]\nposition = Vector3(0, 0.15, 21)\n')
    nodes.append('[node name="CameraRig" parent="." node_paths=PackedStringArray("player") instance=ExtResource("3")]\nposition = Vector3(0, 1.5, 21)\nplayer = NodePath("../Player")\n')
    nodes.append('[node name="SpringArm3D" parent="CameraRig" index="0"]\nrotation = Vector3(-0.087266, 0, 0)\n')
    nodes.append('[editable path="CameraRig"]\n')
    (BASE / 'level.tscn').write_text('\n'.join(lines + resources + nodes))
    print(f'Built editable dream pool: {len(nodes)} nodes; {index} architectural pieces.')

if __name__ == '__main__':
    build()
