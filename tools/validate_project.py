"""Read-only project checks. Does not replace Godot import or script compilation."""
from pathlib import Path
from collections import Counter
import argparse
import hashlib
import json
import re

ROOT = Path(__file__).resolve().parents[1]
SKIP = {'.godot', '.git', '.backup', 'android', '__pycache__'}
TEXT = {'.gd', '.tscn', '.tres', '.godot', '.cfg', '.import', '.gdshader'}
KNOWN_MISSING = {
    'addons/boujie_water_shader/icons/Ocean_Avatar.svg',
    'addons/boujie_water_shader/icons/another_avatar.png',
    'src/actors/player/models/Minecraft/MineZzh.glb',
}


def check(migration=None):
    errors, warnings = [], []
    files = sorted(p for p in ROOT.rglob('*') if p.is_file()
                   and not SKIP.intersection(p.relative_to(ROOT).parts))
    texts = {p: p.read_text(encoding='utf-8') for p in files if p.suffix in TEXT}
    references = 0
    uid_paths = {}
    for p in files:
        uid = None
        if p.suffix == '.uid':
            uid = p.read_text().strip()
            target = Path(str(p)[:-4])
            if not target.exists():
                errors.append(f'Orphan UID: {p.relative_to(ROOT)}')
        elif p.suffix in {'.tscn', '.tres', '.import'}:
            match = re.search(r'\buid="(uid://[^"]+)"', texts[p])
            if match:
                uid = match[1]
            target = Path(str(p)[:-7]) if p.suffix == '.import' else p
        if uid:
            if uid in uid_paths and uid_paths[uid] != target:
                errors.append(f'Duplicate UID {uid}: {target.relative_to(ROOT)}')
            uid_paths[uid] = target
    for p, text in texts.items():
        name = str(p.relative_to(ROOT))
        # Ignore full-line comments; generated cache paths are rebuilt by Godot.
        active = '\n'.join(line for line in text.splitlines()
                           if not line.lstrip().startswith(('#', ';', '//')))
        for resource in re.findall(r'"\*?(res://[^"\n]+)"', active):
            references += 1
            rel = resource[6:]
            if (rel.startswith('.godot/') or (ROOT / rel).exists()
                    or (name == 'addons/3d-first-person-wasd-input-actions/add_script_templates.gd'
                        and rel == 'script_templates/')):
                continue
            message = f'{name}: missing {resource}'
            if p.suffix == '.import' and rel in KNOWN_MISSING:
                warnings.append(message)
            else:
                errors.append(message)
        if p.suffix in {'.tscn', '.tres'}:
            for kind, declaration in [('ExtResource', 'ext_resource'), ('SubResource', 'sub_resource')]:
                ids = re.findall(r'^\[' + declaration + r'\b[^\n]*\bid="([^"]+)"', text, re.M)
                duplicates = [key for key, count in Counter(ids).items() if count > 1]
                if duplicates:
                    errors.append(f'{name}: duplicate {kind} IDs {duplicates}')
                used = set(re.findall(kind + r'\("([^"]+)"\)', text))
                missing = used - set(ids)
                if missing:
                    errors.append(f'{name}: undefined {kind} IDs {sorted(missing)}')
    config = (ROOT / 'project.godot').read_text()
    main = re.search(r'^run/main_scene="([^"]+)"', config, re.M)
    menu = ROOT / 'src/ui/main_menu/main_menu.tscn'
    if not main or uid_paths.get(main[1], ROOT / main[1].removeprefix('res://')) != menu:
        errors.append('Main scene does not resolve to the main menu')
    if '*res://src/core/scene_loader/scene_loader.tscn' not in config:
        errors.append('Scene loader autoload path is missing')
    menu_script = ROOT / 'src/ui/main_menu/menu_view.gd'
    if 'res://src/levels/main/level.tscn' not in menu_script.read_text():
        errors.append('Main menu level path is missing')
    print(f'Checked {len(files)} files, {references} resource references, {len(uid_paths)} UIDs')
    if migration:
        manifest_path = Path(migration)
        manifest = json.loads(manifest_path.read_text())
        moves = manifest['moves']
        edited = set(manifest['edited_files'])
        unchanged = scenes = 0
        for old, digest in manifest['sha256_before'].items():
            new = moves.get(old, old)
            p = ROOT / new
            if not p.exists():
                errors.append(f'Migration lost file: {old} -> {new}')
                continue
            if old not in edited:
                if hashlib.sha256(p.read_bytes()).hexdigest() != digest:
                    # The two known import repairs are deliberate post-migration changes.
                    if new in {
                        'example/boujie_water_shader/obelisk/normal.tga.import',
                        'example/boujie_water_shader/pedestal/MetalPlates_Normal_03.tga.import',
                    }:
                        continue
                    errors.append(f'Unexpected content change: {new}')
                else:
                    unchanged += 1
            backup = manifest_path.parent / old
            if old.endswith('.tscn') and backup.exists():
                before = backup.read_text()
                after = p.read_text()
                for pattern, label in [(r'^\[node [^\n]+', 'node tree'),
                                       (r'^\[gd_scene[^\n]+', 'scene UID/header')]:
                    if re.findall(pattern, before, re.M) != re.findall(pattern, after, re.M):
                        errors.append(f'Migration changed {label}: {new}')
                scenes += 1
            if old.endswith('.uid') and backup.exists() and backup.read_bytes() != p.read_bytes():
                errors.append(f'Migration changed script UID: {new}')
        current_names = {str(p.relative_to(ROOT)) for p in files}
        for old, new in moves.items():
            if old in current_names:
                errors.append(f'Old migration path still exists: {old}')
        print(f'Migration: {len(moves)} destinations checked; {unchanged} unchanged hashes; {scenes} scene trees/headers compared')
    for message in sorted(set(warnings)):
        print('WARNING:', message)
    for message in sorted(set(errors)):
        print('ERROR:', message)
    print(f'Result: {len(set(errors))} errors, {len(set(warnings))} warnings')
    return bool(errors)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--migration', help='Absolute path to a migration manifest for one-time integrity checks')
    args = parser.parse_args()
    raise SystemExit(check(args.migration))
