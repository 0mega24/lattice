#!/usr/bin/env python3
"""Display discovery, Shale IPC changes, timed rollback and saved topologies."""
import contextlib
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parent.parent
PROBE = ROOT / '.runtime/display-probe'
CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'lattice'
SAVED = CONFIG / 'display-layouts.json'
LUA = CONFIG / 'display-layouts.lua'
RUNTIME = Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / ('lattice-displays-' + hashlib.sha256(str(ROOT).encode()).hexdigest()[:12])
TRANSFORMS = ['normal', '90', '180', '270', 'flipped', 'flipped-90', 'flipped-180', 'flipped-270']
# Shale accepts this range and, like wp_fractional_scale_v1, uses 1/120 steps.
SCALE_MIN, SCALE_MAX = 0.5, 8


def snap_scale(value):
    return round(value * 120) / 120


def scale_text(value):
    return f'{value:.6g}'


def command(args, timeout=6):
    result = subprocess.run([str(a) for a in args], capture_output=True, text=True, timeout=timeout)
    if result.returncode:
        raise ValueError(result.stderr.strip() or result.stdout.strip() or f'{Path(str(args[0])).name} failed')
    return result.stdout


def atomic(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(prefix='.' + path.name, dir=path.parent)
    try:
        with os.fdopen(fd, 'w') as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(name, path)
    finally:
        if os.path.exists(name):
            os.unlink(name)


def read(path, default=None):
    try:
        return json.loads(path.read_text())
    except FileNotFoundError:
        return default


@contextlib.contextmanager
def locked():
    RUNTIME.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (RUNTIME / 'lock').open('a') as stream:
        fcntl.flock(stream, fcntl.LOCK_EX)
        yield


def discover():
    if not PROBE.exists() or PROBE.stat().st_mtime < max((ROOT / 'scripts/display-probe.c').stat().st_mtime,
                                                        (ROOT / 'scripts/protocol/wlr-output-management-unstable-v1.xml').stat().st_mtime):
        command([ROOT / 'scripts/build-display-probe'], timeout=30)
    outputs = json.loads(command([PROBE]))
    for output in outputs:
        # EDID serial survives connector renames on docks. Non-unique EDIDs
        # deliberately retain their connector to avoid swapping identical panels.
        output['identity'] = ':'.join([output['make'], output['model'], output['serial'] or output['connector']])
        current = {key: output[key] for key in ('width', 'height', 'refresh')}
        if current['width'] > 0 and current['height'] > 0 and not any(
                all(mode[key] == current[key] for key in current) for mode in output['modes']):
            output['modes'].append(dict(current, preferred=False))
        output['modes'].sort(key=lambda m: (-m['width'], -m['height'], -m['refresh']))
        if not output['width'] and output['modes']:
            mode = next((m for m in output['modes'] if m['preferred']), output['modes'][0])
            output.update({key: mode[key] for key in ('width', 'height', 'refresh')})
    identities = [o['identity'] for o in outputs]
    for output in outputs:
        if identities.count(output['identity']) > 1:
            output['identity'] += ':' + output['connector']
    return sorted(outputs, key=lambda o: o['connector'])


def signature(outputs):
    return json.dumps(sorted(o['identity'] for o in outputs), separators=(',', ':'))


def config(output):
    entry = {k: output[k] for k in ('identity', 'connector', 'enabled', 'x', 'y', 'width', 'height', 'refresh', 'scale', 'transform')}
    # Shale reports scale as wl_fixed; snap so saved layouts compare equal.
    entry['scale'] = snap_scale(entry['scale'])
    return entry


def validate(wanted, connected):
    if not isinstance(wanted, list) or len(wanted) != len(connected):
        raise ValueError('Displays changed. Refresh the layout and try again.')
    live = {o['connector']: o for o in connected}
    if {o.get('connector') for o in wanted} != set(live):
        raise ValueError('Displays changed. Refresh the layout and try again.')
    result = []
    for item in wanted:
        output = live[item['connector']]
        entry = config(output)
        if not isinstance(item.get('enabled'), bool):
            raise ValueError('Enabled must be true or false')
        entry['enabled'] = item['enabled']
        scale = item.get('scale')
        if not isinstance(scale, (int, float)) or isinstance(scale, bool) or not math.isfinite(scale) or not SCALE_MIN <= scale <= SCALE_MAX:
            raise ValueError(f'Invalid scale; use a factor from {SCALE_MIN:g} to {SCALE_MAX:g}')
        entry['scale'] = snap_scale(scale)
        for field, low, high in [('x', -32768, 32767), ('y', -32768, 32767), ('transform', 0, 7)]:
            value = item.get(field)
            if not isinstance(value, (int, float)) or isinstance(value, bool) or not math.isfinite(value) or int(value) != value or not low <= value <= high:
                raise ValueError(f'Invalid {field}; use a whole number from {low} to {high}')
            entry[field] = int(value)
        mode = tuple(item.get(k) for k in ('width', 'height', 'refresh'))
        advertised = {tuple(m[k] for k in ('width', 'height', 'refresh')) for m in output['modes']}
        advertised.add(tuple(output[k] for k in ('width', 'height', 'refresh')))
        if entry['enabled'] and (mode not in advertised or not mode[0] or not mode[1]):
            raise ValueError(f"Choose an advertised mode for {output['connector']}")
        if entry['enabled']:
            entry.update(dict(zip(('width', 'height', 'refresh'), mode)))
        result.append(entry)
    if not any(o['enabled'] for o in result):
        raise ValueError('Keep at least one display enabled')
    return result


def configure(outputs, best_effort=False, previous=None):
    errors = []
    known = {o['connector']: o for o in previous or []}
    # Enable/move replacements before switching any output off. Only send
    # changed fields: moving/rotating must not accidentally perform a modeset.
    for output in sorted(outputs, key=lambda o: not o['enabled']):
        before = known.get(output['connector'])
        enabling = output['enabled'] and (before is None or not before['enabled'])
        args = [ROOT / 'scripts/shalec', 'monitor', output['connector']]
        if before is None or output['enabled'] != before['enabled']:
            args += ['--enabled', str(output['enabled']).lower()]
        if output['enabled']:
            dimensions_changed = before is None or any(output[k] != before[k] for k in ('width', 'height'))
            rate_changed = output['refresh'] > 0 and (before is None or output['refresh'] != before['refresh'])
            if enabling or dimensions_changed or rate_changed:
                mode = f"{output['width']}x{output['height']}"
                if output['refresh'] > 0:
                    mode += f"@{output['refresh'] / 1000:g}"
                args += ['--mode', mode]
            if enabling or snap_scale(output['scale']) != snap_scale(before['scale']):
                args += ['--scale', scale_text(output['scale'])]
            if enabling or output['transform'] != before['transform']:
                args += ['--transform', TRANSFORMS[output['transform']]]
            if enabling or any(output[k] != before[k] for k in ('x', 'y')):
                args += ['--pos', f"{output['x']},{output['y']}"]
        if len(args) == 3:
            continue
        try:
            command(args, timeout=4)
        except (ValueError, subprocess.TimeoutExpired) as error:
            errors.append(f"{output['connector']}: {error}")
            if not best_effort:
                raise ValueError(errors[-1]) from error
    return errors


def rollback(pending):
    # Missing heads are normal if a cable was pulled during the test.
    live = None
    try:
        live = discover()
        connectors = {o['connector'] for o in live}
        before = [o for o in pending['before'] if o['connector'] in connectors]
        if before and not any(o['enabled'] for o in before):
            rescue = next((o for o in live if o['enabled']), next((o for o in live if o['width'] and o['height']), None))
            if rescue:
                before = [o for o in before if o['connector'] != rescue['connector']]
                before.append(dict(config(rescue), enabled=True, x=0, y=0))
    except (ValueError, subprocess.SubprocessError):
        before = pending['before']
    errors = configure(before, best_effort=True, previous=live)
    (RUNTIME / 'pending.json').unlink(missing_ok=True)
    if errors:
        atomic(RUNTIME / 'error.json', json.dumps({'error': 'Could not fully restore the previous layout: ' + '; '.join(errors)}))
    return errors


def watch(token):
    while True:
        time.sleep(.25)
        with locked():
            pending = read(RUNTIME / 'pending.json')
            if not pending or pending['token'] != token:
                return
            if time.time() >= pending['deadline']:
                rollback(pending)
                return


def export_lua(outputs):
    def lua_string(value):
        # Lua escapes for strings emitted by json.dumps are identical here
        # except control characters, which use fixed-width decimal escapes.
        return '"' + ''.join('\\%03d' % ord(c) if ord(c) < 32 else '\\' + c if c in '\\"' else c for c in value) + '"'
    lines = ['-- Generated by Quickshell Displays. Optional: call this after monitors.setup().', 'return function()']
    for o in outputs:
        selector = o['identity'] if o['identity'].count(':') == 2 else o['connector']
        # Without a serial the generated identity is a shell matching key,
        # not necessarily Shale\'s identity string; use the connector instead.
        if selector.endswith(':' + o['connector']):
            selector = o['connector']
        mode = f"{o['width']}x{o['height']}" + (f"@{o['refresh'] / 1000:g}" if o['refresh'] else '')
        fields = f"pos = {{{o['x']}, {o['y']}}}, scale = {scale_text(o['scale'])}, transform = {lua_string(TRANSFORMS[o['transform']])}, enabled = {str(o['enabled']).lower()}"
        if o['enabled']:
            fields += ', mode = ' + lua_string(mode)
        lines.append(f'    monitor({lua_string(selector)}, {{{fields}}})')
    return '\n'.join(lines + ['end', ''])


def state(outputs=None):
    outputs = discover() if outputs is None else outputs
    pending = read(RUNTIME / 'pending.json')
    saved = read(SAVED, {'version': 1, 'profiles': {}})
    return {'outputs': outputs, 'signature': signature(outputs), 'hasSaved': signature(outputs) in saved['profiles'],
            'pending': {'token': pending['token'], 'deadline': pending['deadline']} if pending else None,
            'error': read(RUNTIME / 'error.json', {}).get('error', '')}


def handle(request):
    action = request.get('action', 'query')
    with locked():
        pending = read(RUNTIME / 'pending.json')
        if action == 'revert':
            if pending:
                rollback(pending)
            return state()
        if action == 'keep':
            if not pending or pending['token'] != request.get('token') or time.time() >= pending['deadline']:
                raise ValueError('This display test has expired')
            current = discover()
            if signature(current) != signature(pending['after']):
                raise ValueError('Displays changed during the test; revert and refresh')
            # Confirm only what was actually tested, including observed positions.
            actual = [config(o) for o in current]
            saved = read(SAVED, {'version': 1, 'profiles': {}})
            saved['profiles'][signature(current)] = actual
            atomic(SAVED, json.dumps(saved, indent=2) + '\n')
            atomic(LUA, export_lua(actual))
            (RUNTIME / 'pending.json').unlink()
            return state(current)
        if action == 'apply':
            if pending:
                raise ValueError('Keep or revert the current test first')
            connected = discover()
            after = validate(request.get('outputs'), connected)
            pending = {'token': secrets.token_hex(16), 'deadline': time.time() + 25,
                       'before': [config(o) for o in connected], 'after': after}
            atomic(RUNTIME / 'pending.json', json.dumps(pending))
            # Guard outlives the UI and exists before the first IPC change.
            try:
                subprocess.Popen([sys.executable, str(Path(__file__).resolve()), 'watch', pending['token']],
                                 stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
                configure(after, previous=connected)
            except (OSError, ValueError, subprocess.SubprocessError):
                rollback(pending)
                raise
            (RUNTIME / 'error.json').unlink(missing_ok=True)
            return state()
        if action == 'restore':
            if pending:
                return state()
            outputs = discover()
            profile = read(SAVED, {'version': 1, 'profiles': {}})['profiles'].get(signature(outputs))
            if profile:
                by_identity = {o['identity']: o for o in outputs}
                wanted = [dict(o, connector=by_identity[o['identity']]['connector']) for o in profile]
                validated = validate(wanted, outputs)
                before = [config(o) for o in outputs]
                changes = [o for o in validated if o not in before]
                try:
                    configure(changes, previous=outputs)
                except (OSError, ValueError, subprocess.SubprocessError):
                    configure(before, best_effort=True, previous=discover())
                    raise
                return state()
            return state(outputs)
        if action != 'query':
            raise ValueError('Unknown display operation')
        return state()


def main():
    if len(sys.argv) == 3 and sys.argv[1] == 'watch':
        watch(sys.argv[2])
        return
    try:
        print(json.dumps(handle(json.loads(sys.stdin.readline() or '{}'))))
    except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as error:
        print(json.dumps({'error': str(error)}))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
