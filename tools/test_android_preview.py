"""Synthetic ZIP tests for Android asset validation; not an actual APK export."""
import io
import json
import unittest
import zipfile
from android_preview import ROOT, check_assets


def fixture(omit=None, replace=None, architecture='arm64-v8a'):
    manifest = ROOT / 'content/manifest.json'
    files = {'AndroidManifest.xml': b'fixture',
             f'lib/{architecture}/libgodot_android.so': b'fixture',
             'assets/content/manifest.json': manifest.read_bytes()}
    for relative in json.loads(manifest.read_text())['sections'].values():
        files['assets/content/' + relative] = (ROOT / 'content' / relative).read_bytes()
    for path in (ROOT / 'content/stories').glob('*.ink.json'):
        files['assets/' + path.relative_to(ROOT).as_posix()] = path.read_bytes()
    if omit:
        del files[omit]
    if replace:
        files.update(replace)
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, 'w', zipfile.ZIP_DEFLATED) as archive:
        for name, value in files.items():
            archive.writestr(name, value)
    stream.seek(0)
    return zipfile.ZipFile(stream)


class AndroidAssetsTest(unittest.TestCase):
    def test_complete(self):
        with fixture() as archive:
            check_assets(archive)

    def test_missing_section(self):
        with fixture(omit='assets/content/session.json') as archive:
            with self.assertRaisesRegex(ValueError, 'Missing content section'):
                check_assets(archive)

    def test_changed_catalog(self):
        with fixture(replace={'assets/content/locales/en.json': b'{}'}) as archive:
            with self.assertRaisesRegex(ValueError, 'Packed content differs'):
                check_assets(archive)

    def test_changed_ink(self):
        with fixture(replace={'assets/content/stories/amgad.ink.json': b'{}'}) as archive:
            with self.assertRaisesRegex(ValueError, 'Packed content differs: stories/amgad.ink.json'):
                check_assets(archive)

    def test_wrong_architecture(self):
        with fixture(architecture='x86_64') as archive:
            with self.assertRaisesRegex(ValueError, 'architecture'):
                check_assets(archive)

    def test_fixture_leak(self):
        with fixture(replace={'assets/tests/fixtures/demo.json': b'{}'}) as archive:
            with self.assertRaisesRegex(ValueError, 'fixtures leaked'):
                check_assets(archive)


if __name__ == '__main__':
    unittest.main()
