"""Test build orchestration with fake tools; this never builds an Android APK."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SOURCE = Path(__file__).resolve().parents[1] / 'tools/android/build_debug_apk.sh'


class AndroidBuildHelperTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.script = self.root / 'tools/android/build_debug_apk.sh'
        self.script.parent.mkdir(parents=True)
        shutil.copy2(SOURCE, self.script)
        self.sdk = self.root / 'sdk'
        self.tools = self.sdk / 'build-tools/35.0.0'
        self.tools.mkdir(parents=True)
        self.jdk = self.root / 'jdk'
        (self.jdk / 'bin').mkdir(parents=True)
        self.write_tool(self.jdk / 'bin/java', 'exit 0')
        self.godot = self.root / 'godot'
        self.write_tool(self.godot, '''
if [[ "$*" == *--version* ]]; then
  printf '%s\\n' "${FAKE_VERSION:-4.5.stable.official.test}"
elif [[ "$*" == *--export-debug* ]]; then
  printf 'fake test payload, not an APK' > "${@: -1}"
  exit "${FAKE_EXPORT_EXIT:-0}"
fi
''')
        self.write_tool(self.tools / 'apksigner', 'exit "${FAKE_SIGNATURE_EXIT:-0}"')
        self.write_tool(self.tools / 'aapt', '''
if [[ "${FAKE_BAD_MANIFEST:-0}" == 1 ]]; then
  printf "package: name='wrong.package'\\n"
else
  printf "package: name='com.builditdontbreakit.prototype'\\napplication-debuggable\\nnative-code: 'arm64-v8a'\\n"
fi
''')
        self.env = dict(os.environ, GODOT_BIN=str(self.godot), ANDROID_HOME=str(self.sdk), JAVA_HOME=str(self.jdk))
        self.output = self.root / 'build/android'

    def tearDown(self):
        self.temp.cleanup()

    def write_tool(self, path, body):
        path.write_text('#!/usr/bin/env bash\nset -eu\n' + body + '\n')
        path.chmod(0o755)

    def run_helper(self, **overrides):
        return subprocess.run(['bash', str(self.script)], env=dict(self.env, **overrides), capture_output=True, text=True)

    def assert_candidate_removed(self):
        self.assertFalse(list(self.output.glob('.debug-*.apk')))

    def test_missing_executable_is_actionable(self):
        result = self.run_helper(GODOT_BIN='/missing/godot')
        self.assertEqual(result.returncode, 2)
        self.assertIn('GODOT_BIN', result.stderr)

    def test_wrong_engine_version_stops_before_export(self):
        result = self.run_helper(FAKE_VERSION='4.6.stable.official.test')
        self.assertEqual(result.returncode, 2)
        self.assertFalse(self.output.exists())

    def test_missing_sdk_tools_are_reported(self):
        (self.tools / 'apksigner').unlink()
        result = self.run_helper()
        self.assertEqual(result.returncode, 2)
        self.assertIn('Build-Tools 35.0.0', result.stderr)

    def test_export_failure_keeps_previous_artifact_and_cleans_candidate(self):
        self.output.mkdir(parents=True)
        previous = self.output / 'build-it-dont-break-it.apk'
        previous.write_text('previous artifact')
        result = self.run_helper(FAKE_EXPORT_EXIT='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(previous.read_text(), 'previous artifact')
        self.assert_candidate_removed()

    def test_invalid_signature_is_not_promoted(self):
        result = self.run_helper(FAKE_SIGNATURE_EXIT='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.output / 'build-it-dont-break-it.apk').exists())
        self.assert_candidate_removed()

    def test_wrong_manifest_is_not_promoted(self):
        result = self.run_helper(FAKE_BAD_MANIFEST='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.output / 'build-it-dont-break-it.apk').exists())
        self.assert_candidate_removed()

    def test_successful_tool_sequence_promotes_only_verified_candidate(self):
        result = self.run_helper()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.output / 'build-it-dont-break-it.apk').read_text(), 'fake test payload, not an APK')
        self.assertTrue((self.output / 'build-it-dont-break-it.apk.sha256').is_file())
        self.assertTrue((self.output / 'debug-manifest.txt').is_file())
        self.assert_candidate_removed()


if __name__ == '__main__':
    unittest.main()
