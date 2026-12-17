"""Prepare and inspect a debug APK from verified upstream templates (never a store release)."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import zipfile

from release import check, git
from verify_toolchain import ROOT, verified_engine, digest

PACKAGE = 'com.nilekiosk.playtest'
BUILD_TOOLS = '35.0.1'


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sdk_paths():
    java = Path(os.environ['JAVA_HOME']).resolve()
    sdk = Path(os.environ.get('ANDROID_HOME') or os.environ['ANDROID_SDK_ROOT']).resolve()
    require((java / 'bin/keytool').is_file(), 'Missing JAVA_HOME keytool (JDK 17 recommended)')
    require((sdk / 'platform-tools/adb').is_file(), 'Missing Android platform-tools')
    for tool in ('aapt', 'apksigner', 'zipalign'):
        require((sdk / 'build-tools' / BUILD_TOOLS / tool).is_file(), f'Missing Android {BUILD_TOOLS} {tool}')
    require((sdk / 'platforms/android-35/android.jar').is_file(), 'Missing Android platform 35')
    return java, sdk


def prepare():
    toolchain = verified_engine('android')
    java, sdk = sdk_paths()
    version = '.'.join(toolchain['version'].split('.')[:2])
    settings = ROOT / '.cache/config/godot' / f'editor_settings-{version}.tres'
    settings.parent.mkdir(parents=True, exist_ok=True)
    data = settings.read_text() if settings.exists() else '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
    require('[resource]' in data, 'Unexpected Godot editor settings format')
    for key, value in [('export/android/java_sdk_path', java), ('export/android/android_sdk_path', sdk)]:
        line = key + ' = ' + json.dumps(str(value))
        pattern = r'^' + re.escape(key) + r'\s*=.*$'
        data = re.sub(pattern, lambda _: line, data, flags=re.M) if re.search(pattern, data, re.M) else data.rstrip() + '\n' + line + '\n'
    settings.write_text(data)
    print(json.dumps(toolchain, indent=2))


def check_assets(archive):
    names = set(archive.namelist())
    require(archive.testzip() is None, 'APK ZIP CRC failed')
    require('AndroidManifest.xml' in names, 'Missing Android manifest')
    require('assets/content/manifest.json' in names, 'Missing packed content manifest')
    expected = json.loads((ROOT / 'content/manifest.json').read_text())
    require(json.loads(archive.read('assets/content/manifest.json')) == expected, 'Packed manifest differs')
    for relative in expected['sections'].values():
        path = ROOT / 'content' / relative
        require('assets/content/' + relative in names, f'Missing content section: {relative}')
        require(archive.read('assets/content/' + relative) == path.read_bytes(), f'Packed content differs: {relative}')
    for path in (ROOT / 'content/stories').glob('*.ink.json'):
        relative = path.relative_to(ROOT).as_posix()
        require('assets/' + relative in names and archive.read('assets/' + relative) == path.read_bytes(), f'Missing/mismatched compiled story: {relative}')
    require(not any(name.startswith('assets/tests/') for name in names), 'Test fixtures leaked into APK')
    architectures = {name.split('/')[1] for name in names if name.startswith('lib/') and name.endswith('.so')}
    require(architectures == {'arm64-v8a'}, 'Unexpected APK architecture(s): ' + str(architectures))
    require('lib/arm64-v8a/libgodot_android.so' in names, 'Missing Godot ARM64 runtime')


def verify_export_log(log):
    """Fail on export errors; only classify known engine-exit diagnostics after completion.

    Export status and APK signature/content verification remain separate hard gates.
    Preserve the original log, including the teardown diagnostics, in CI.
    """
    lines = re.sub(r'\x1b\[[0-?]*[ -/]*[@-~]', '', log).splitlines()
    complete = False
    signed = False
    verifying = False
    teardown = []
    known_exit = (
        r'ERROR: \d+ resources? still in use at exit \(run with --verbose for details\)\.',
        r"ERROR: \d+ RID allocations of type '(?:N16RendererViewport8ViewportE|PN13RendererDummy14TextureStorage12DummyTextureE|PN18TextServerAdvanced22ShapedTextDataAdvancedE|PN18TextServerAdvanced12FontAdvancedE)' were leaked at exit\.",
    )
    for raw in lines:
        line = raw.strip()
        signed = signed or line == 'Signed'
        verifying = verifying or bool(re.fullmatch(r'\[\s*\d+%\s*\] export \| Verifying APK\.\.\.', line))
        if re.fullmatch(r'\[\s*DONE\s*\] export', line) and signed and verifying:
            complete = True
        if 'SCRIPT ERROR:' in line or 'Parse Error:' in line or 'Compile Error:' in line or line.startswith('ERROR:'):
            if complete and any(re.fullmatch(pattern, line) for pattern in known_exit):
                teardown.append(line)
            else:
                raise ValueError('Android export diagnostic: ' + line)
    require(complete, 'Missing signed/verified Android export completion markers')
    return teardown


def verify(apk):
    toolchain = verified_engine('android')
    _, sdk = sdk_paths()
    tools = sdk / 'build-tools' / BUILD_TOOLS
    version = check()
    git('diff', '--exit-code', 'HEAD', '--')
    with zipfile.ZipFile(apk) as archive:
        check_assets(archive)
    badging = subprocess.check_output([str(tools / 'aapt'), 'dump', 'badging', str(apk)], text=True)
    require("package: name='" + PACKAGE + "'" in badging, 'Unexpected APK package')
    require("versionName='" + version + "'" in badging, 'APK version differs from VERSION')
    signing = subprocess.check_output([str(tools / 'apksigner'), 'verify', '--verbose', '--print-certs', str(apk)], text=True)
    out = apk.parent
    (out / 'APK-BADGING.txt').write_text(badging)
    (out / 'APK-SIGNATURE.txt').write_text(signing)
    manifest = {'platform': 'android-arm64', 'channel': 'debug-playtest', 'package': PACKAGE,
                'version': version, 'source_commit': git('rev-parse', 'HEAD'),
                'source_dirty': bool(git('status', '--porcelain', '--untracked-files=all')),
                'toolchain': toolchain, 'apk': apk.name, 'bytes': apk.stat().st_size,
                'sha256': digest(apk), 'device_qualified': False,
                'signing': 'local/CI development key, not a store signing key'}
    (out / 'BUILD-ANDROID.json').write_text(json.dumps(manifest, indent=2) + '\n')
    (out / (apk.name + '.sha256')).write_text(manifest['sha256'] + '  ' + apk.name + '\n')
    print(json.dumps(manifest, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('prepare')
    sub.add_parser('verify').add_argument('apk', type=Path)
    sub.add_parser('check-log').add_argument('log', type=Path)
    args = parser.parse_args()
    if args.command == 'prepare':
        prepare()
    elif args.command == 'check-log':
        for diagnostic in verify_export_log(args.log.read_text()):
            print('Known editor-exit diagnostic (retained in export log): ' + diagnostic)
    else:
        verify(args.apk.resolve())
