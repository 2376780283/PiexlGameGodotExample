"""One-time, backed-up migration to the documented project layout. Run from any directory."""
from pathlib import Path
import hashlib
import json
import re
import shutil
from datetime import datetime

ROOT = Path('/storage/emulated/0/IsGodotServalGame')
MOVES = {
    'ui/initiate/': 'src/ui/main_menu/',
    'ui/joystick/': 'src/ui/controls/joystick/',
    'ui/load/': 'src/core/scene_loader/',
    'ui/transition/': 'src/ui/transitions/',
    'ui/fonts/': 'assets/fonts/',
    'ui/maintexture/': 'assets/ui/buttons/',
    'audio/': 'assets/audio/',
    'world/common/': 'src/interactions/',
    'world/monster/': 'src/actors/monsters/',
    'world/scp/': 'assets/models/scp/',
    'world/textures/': 'assets/environment/',
    'world/level.gd': 'src/levels/main/level.gd',
    'world/level.gd.uid': 'src/levels/main/level.gd.uid',
    'world/level.tscn': 'src/levels/main/level.tscn',
    'DebugOverla/PerformanceDashboard/': 'src/debug/performance_dashboard/',
    'Readme.md': 'docs/third_party/easy_menus/README.md',
    'Screenshots/': 'docs/third_party/easy_menus/Screenshots/',
    'EasyMenusLogo.png': 'docs/third_party/easy_menus/EasyMenusLogo.png',
    'EasyMenusLogo.png.import': 'docs/third_party/easy_menus/EasyMenusLogo.png.import',
    'src/actors/player/scripts/center_gd_script.gd': 'src/actors/player/ui/crosshair.gd',
    'src/actors/player/scripts/center_gd_script.gd.uid': 'src/actors/player/ui/crosshair.gd.uid',
    'src/actors/player/scripts/camera_rig.gd': 'src/actors/player/camera/camera_rig.gd',
    'src/actors/player/scripts/camera_rig.gd.uid': 'src/actors/player/camera/camera_rig.gd.uid',
}
RENAMES = {
    'src/ui/main_menu/initiate': 'src/ui/main_menu/main_menu',
    'src/interactions/Interactable': 'src/interactions/interactable',
    'src/actors/monsters/monsterA': 'src/actors/monsters/patrol_monster',
    'src/actors/monsters/monsterB': 'src/actors/monsters/search_monster',
    'src/debug/performance_dashboard/PerformanceDashboard': 'src/debug/performance_dashboard/performance_dashboard',
}
TEXT_SUFFIXES = {'.gd', '.tscn', '.tres', '.godot', '.cfg', '.import', '.gdshader', '.md', '.json'}


def active_files():
    return [p for p in ROOT.rglob('*') if p.is_file() and not
            any(part in {'.godot', '.git', '.backup', 'android'} for part in p.relative_to(ROOT).parts)]


def destination(name):
    for old, new in MOVES.items():
        if name == old or (old.endswith('/') and name.startswith(old)):
            name = new + name[len(old):]
            break
    for old, new in RENAMES.items():
        if name.startswith(old + '.'):
            return new + name[len(old):]
    return name


def main():
    if not (ROOT / 'world/level.tscn').exists():
        raise SystemExit('Migration already applied or source layout differs; no changes made.')
    files = active_files()
    mapping = {str(p.relative_to(ROOT)): destination(str(p.relative_to(ROOT))) for p in files}
    moved = {a: b for a, b in mapping.items() if a != b}
    assert len(set(mapping.values())) == len(mapping), 'Destination collision'
    for old, new in moved.items():
        assert not (ROOT / new).exists(), new
    # Include directory references, as well as file references, in one non-cascading pass.
    replacements = {'res://' + a: 'res://' + b for a, b in moved.items()}
    replacements.update({'res://' + a: 'res://' + b for a, b in MOVES.items() if a.endswith('/')})
    pattern = re.compile('|'.join(re.escape(k) for k in sorted(replacements, key=len, reverse=True)))
    edits = {}
    for p in files:
        if p.suffix not in TEXT_SUFFIXES or p.name == 'reorganize_project.py':
            continue
        try:
            original = p.read_text(encoding='utf-8')
        except UnicodeDecodeError:
            continue
        updated = pattern.sub(lambda match: replacements[match.group()], original)
        if updated != original:
            edits[str(p.relative_to(ROOT))] = updated
    backup = ROOT / '.backup' / ('architecture_' + datetime.now().strftime('%Y%m%d_%H%M%S'))
    backup.mkdir(parents=True)
    for name in sorted(set(moved) | set(edits)):
        target = backup / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / name, target)
    manifest = {
        'moves': moved,
        'edited_files': sorted(edits),
        'sha256_before': {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in files},
    }
    (backup / 'manifest.json').write_text(json.dumps(manifest, indent=2, ensure_ascii=False))
    for old, new in moved.items():
        target = ROOT / new
        target.parent.mkdir(parents=True, exist_ok=True)
        (ROOT / old).rename(target)
    for old, content in edits.items():
        (ROOT / mapping[old]).write_text(content, encoding='utf-8')
    for folder in ['ui', 'world', 'DebugOverla', 'audio', 'Screenshots']:
        base = ROOT / folder
        if base.exists():
            for p in sorted(base.rglob('*'), key=lambda p: len(p.parts), reverse=True):
                if p.is_dir() and not any(p.iterdir()):
                    p.rmdir()
            if not any(base.iterdir()):
                base.rmdir()
    print(json.dumps({'moved_files': len(moved), 'updated_text_files': len(edits), 'backup': str(backup)}, ensure_ascii=False))


if __name__ == '__main__':
    main()
