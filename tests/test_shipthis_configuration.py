"""Local ShipThis configuration/wrapper checks; no cloud builds are started."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import uuid

ROOT = Path(__file__).resolve().parents[1]


class ShipThisConfigurationTest(unittest.TestCase):
    def test_this_game_has_its_own_remote_identity(self):
        config = json.loads((ROOT / 'shipthis.json').read_text())
        self.assertEqual(str(uuid.UUID(config['project']['id'])), config['project']['id'])
        self.assertNotEqual(config['project']['id'], '18a6f97e-59cf-47a3-af49-6955a538e088')
        self.assertEqual(set(config['project']), {'id'})

    def test_uploads_use_a_runtime_allowlist(self):
        globs = json.loads((ROOT / 'shipthis.json').read_text())['globs']['base']
        self.assertEqual(set(globs['include']), {'project.godot', 'export_presets.cfg', 'assets/**/*', 'scenes/**/*', 'scripts/**/*', 'resources/**/*', 'addons/**/*'})
        for pattern in ['.git/**', '.aws/**', '.agents/**', '.codex/**', '.godot/**', 'docs/**', 'tests/**', 'tools/**', 'data/**', 'build/**', '**/*.keystore', '**/*.jks', '**/.env*']:
            self.assertIn(pattern, globs['exclude'])

    def test_local_helper_still_selects_the_local_apk_preset(self):
        helper = (ROOT / 'tools/android/build_debug_apk.sh').read_text()
        self.assertIn('--export-debug "Android Debug"', helper)
        self.assertIn('com.builditdontbreakit.game', helper)
        self.assertNotIn('com.builditdontbreakit.prototype', helper)


class ShipThisWrapperTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.script = self.root / 'tools/shipthis/build_android.sh'
        self.script.parent.mkdir(parents=True)
        shutil.copy2(ROOT / 'tools/shipthis/build_android.sh', self.script)
        self.record = self.root / 'arguments.json'
        self.fake = self.root / 'shipthis'
        self.fake.write_text('#!' + sys.executable + '\nimport json, os, sys\nfrom pathlib import Path\nPath(os.environ["ARGUMENT_RECORD"]).write_text(json.dumps(sys.argv[1:]))\nprint("mock CLI only; no cloud job")\nsys.exit(int(os.environ.get("FAKE_EXIT", "0")))\n')
        self.fake.chmod(0o755)
        self.env = dict(os.environ, SHIPTHIS_BIN=str(self.fake), ARGUMENT_RECORD=str(self.record))

    def tearDown(self):
        self.temp.cleanup()

    def run_wrapper(self, *arguments, **overrides):
        return subprocess.run(['bash', str(self.script), *arguments], env=dict(self.env, **overrides), capture_output=True, text=True)

    def test_default_keeps_real_signed_builds_unpublished_and_in_cloud(self):
        result = self.run_wrapper()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(self.record.read_text()), ['game', 'ship', '--platform', 'android', '--follow', '--skipPublish'])
        self.assertEqual(len(list((self.root / 'build/android').glob('shipthis-*.log'))), 1)

    def test_dry_run_never_requests_a_build_or_publication(self):
        result = self.run_wrapper('--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(self.record.read_text()), ['game', 'ship', '--platform', 'android', '--dryRun'])
        self.assertFalse((self.root / 'build').exists())

    def test_unknown_options_cannot_remove_publication_protection(self):
        result = self.run_wrapper('--publish')
        self.assertEqual(result.returncode, 2)
        self.assertFalse(self.record.exists())

    def test_cli_failure_survives_log_capture(self):
        result = self.run_wrapper(FAKE_EXIT='3')
        self.assertEqual(result.returncode, 3)


if __name__ == '__main__':
    unittest.main()
