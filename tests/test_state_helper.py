import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HELPER = ROOT / "bin" / "omafocus-state"
PYTHON = "/usr/bin/python3"
MAX_BYTES = 1024 * 1024


class StateHelperTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = Path(self._tmp.name)
        self.home = self.tmp / "home"
        self.home.mkdir()
        self.xdg = self.tmp / "state-base"
        self.xdg.mkdir()
        self.env = {"HOME": str(self.home), "XDG_STATE_HOME": str(self.xdg)}

    def tearDown(self):
        self._tmp.cleanup()

    def run_helper(self, *args, data=b"", env=None, timeout=5):
        return subprocess.run(
            [PYTHON, "-I", "-S", str(HELPER), *args],
            input=data,
            capture_output=True,
            timeout=timeout,
            env=env if env is not None else self.env,
            cwd=str(ROOT),
        )

    def legacy_path(self):
        path = self.home / ".config" / "omarchy" / "omafocus.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        return path

    def test_helper_is_executable_and_has_shebang(self):
        self.assertTrue(os.access(HELPER, os.X_OK))
        self.assertTrue(HELPER.read_bytes().startswith(b"#!/usr/bin/python3"))

    def test_write_read_roundtrip_modes_and_exact_bytes(self):
        payload = b'{"version":1,"task":"focus \\u00e9","done":3}'
        result = self.run_helper("write", data=payload + b"\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, b"ok\n")
        self.assertEqual(result.stderr, b"")

        state_dir = self.xdg / "omafocus"
        state_file = state_dir / "state.json"
        self.assertEqual(stat.S_IMODE(state_dir.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(state_file.stat().st_mode), 0o600)
        self.assertEqual(state_file.read_bytes(), payload)

        result = self.run_helper("read")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, '{"version":1,"task":"focus \u00e9","done":3}\n'.encode("utf-8"))
        self.assertEqual(result.stderr, b"")

    def test_read_compacts_utf8_without_ascii_expansion(self):
        payload = ('{"version":2,"note":"' + "\u00e9" * 300 + '"}\n').encode("utf-8")
        result = self.run_helper("write", data=payload)
        self.assertEqual(result.returncode, 0, result.stderr)
        result = self.run_helper("read")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertLessEqual(len(result.stdout), len(payload))
        self.assertNotIn(b"\\u00e9", result.stdout)
        self.assertEqual(result.stdout, payload)

    def test_missing_read_and_legacy_return_empty_success(self):
        result = self.run_helper("read")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, b"")

        result = self.run_helper("read-legacy", env={"HOME": str(self.home)})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, b"")
        self.assertFalse((self.home / ".config").exists())

    def test_legacy_accepts_0644_and_rejects_symlink_and_fifo(self):
        payload = b'{"status":"running","remaining":1200}'
        legacy = self.legacy_path()
        legacy.write_bytes(payload)
        legacy.chmod(0o644)
        result = self.run_helper("read-legacy")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, payload + b"\n")

        victim = self.tmp / "victim.json"
        victim.write_bytes(b'{"victim":true}')
        victim.chmod(0o600)
        legacy.unlink()
        os.symlink(victim, legacy)
        result = self.run_helper("read-legacy")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertTrue(result.stderr)
        self.assertEqual(victim.read_bytes(), b'{"victim":true}')

        legacy.unlink()
        os.mkfifo(legacy, 0o600)
        result = self.run_helper("read-legacy")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertTrue(result.stderr)

    def test_write_rejects_bad_input_and_preserves_previous_state(self):
        initial = b'{"keep":true}'
        result = self.run_helper("write", data=initial + b"\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        state_dir = self.xdg / "omafocus"
        state_file = state_dir / "state.json"

        cases = {
            "invalid JSON": b'{"a":\n',
            "array": b"[]\n",
            "null": b"null\n",
            "missing newline": b'{"a":1}',
            "extra data": b'{"a":1}\n{"b":2}\n',
            "oversize": b'{"x":"' + b"a" * MAX_BYTES + b'"}\n',
            "invalid UTF-8": b'{"a":"\xff"}\n',
        }
        for label, data in cases.items():
            with self.subTest(label):
                result = self.run_helper("write", data=data)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, b"")
                self.assertTrue(result.stderr)
                self.assertEqual(state_file.read_bytes(), initial)
                self.assertEqual(sorted(p.name for p in state_dir.iterdir()), ["state.json"])

    def test_read_rejects_symlink_state_file(self):
        state_dir = self.xdg / "omafocus"
        state_dir.mkdir(mode=0o700)
        victim = self.tmp / "victim.json"
        victim.write_bytes(b'{"victim":true}')
        victim.chmod(0o600)
        os.symlink(victim, state_dir / "state.json")
        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertTrue(result.stderr)
        self.assertEqual(victim.read_bytes(), b'{"victim":true}')

    def test_rejects_nonfinite_numbers_and_empty_state(self):
        result = self.run_helper("write", data=b'{"version":2,"bad":1e400}\n')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertFalse((self.xdg / "omafocus" / "state.json").exists())

        result = self.run_helper("write", data=b'{"version":2,"bad":"\\ud83d"}\n')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")

        state_file = self.xdg / "omafocus" / "state.json"
        self.assertEqual(self.run_helper("write", data=b'{"keep":1}\n').returncode, 0)
        self.assertEqual(state_file.read_bytes(), b'{"keep":1}')
        state_file.write_bytes(b'{"bad":1e400}\n')
        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertEqual(state_file.read_bytes(), b'{"bad":1e400}\n')

        state_file.write_bytes(b"")
        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        state_file.write_bytes(b'{"keep":1}')

    def test_symlink_state_dir_is_rejected(self):
        target = self.tmp / "target"
        target.mkdir(mode=0o700)
        os.symlink(target, self.xdg / "omafocus", target_is_directory=True)

        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(result.stderr)

        result = self.run_helper("write", data=b'{"a":1}\n')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((target / "state.json").exists())

    def test_fifo_state_file_is_rejected_without_hanging(self):
        state_dir = self.xdg / "omafocus"
        state_dir.mkdir(mode=0o700)
        os.mkfifo(state_dir / "state.json", 0o600)
        result = self.run_helper("read", timeout=5)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertTrue(result.stderr)

    def test_oversize_and_loose_permission_state_files_are_rejected(self):
        state_dir = self.xdg / "omafocus"
        state_dir.mkdir(mode=0o700)
        state_file = state_dir / "state.json"

        state_file.write_bytes(b"{" + b" " * MAX_BYTES)
        state_file.chmod(0o600)
        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(result.stderr)

        state_file.write_bytes(b'{"ok":true}')
        state_file.chmod(0o644)
        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertTrue(result.stderr)
        self.assertEqual(stat.S_IMODE(state_file.stat().st_mode), 0o644)

    def test_write_replaces_symlink_without_touching_target(self):
        state_dir = self.xdg / "omafocus"
        state_dir.mkdir(mode=0o700)
        victim = self.tmp / "victim.json"
        victim.write_bytes(b"must survive")
        victim.chmod(0o600)
        link = state_dir / "state.json"
        os.symlink(victim, link)

        payload = b'{"safe":true}'
        result = self.run_helper("write", data=payload + b"\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(victim.read_bytes(), b"must survive")
        self.assertFalse(link.is_symlink())
        self.assertEqual(link.read_bytes(), payload)
        self.assertEqual(stat.S_IMODE(link.stat().st_mode), 0o600)

    def test_repairs_owned_state_dir_mode_and_relative_xdg_falls_back(self):
        state_dir = self.xdg / "omafocus"
        state_dir.mkdir(mode=0o755)
        result = self.run_helper("read")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(stat.S_IMODE(state_dir.stat().st_mode), 0o700)

        env = {"HOME": str(self.home), "XDG_STATE_HOME": "relative/state"}
        payload = b'{"home":true}'
        result = self.run_helper("write", data=payload + b"\n", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        fallback = self.home / ".local" / "state" / "omafocus" / "state.json"
        self.assertEqual(fallback.read_bytes(), payload)
        self.assertEqual(stat.S_IMODE(fallback.parent.stat().st_mode), 0o700)

    def test_rejects_unknown_command_and_extra_argv(self):
        result = self.run_helper()
        self.assertNotEqual(result.returncode, 0)
        result = self.run_helper("bogus")
        self.assertNotEqual(result.returncode, 0)
        result = self.run_helper("read", str(self.xdg))
        self.assertNotEqual(result.returncode, 0)

    def test_no_pycache_left_in_bin_after_isolated_run(self):
        result = self.run_helper("read")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((ROOT / "bin" / "__pycache__").exists())
        self.assertEqual(list((ROOT / "bin").glob("*.pyc")), [])


    def test_pretty_printed_state_and_legacy_are_normalized_to_one_line(self):
        pretty = b'{\n  "version": 2,\n  "task": "two lines"\n}\n'
        result = self.run_helper("write", data=b'{"version":2,"task":"two lines"}\n')
        self.assertEqual(result.returncode, 0, result.stderr)
        state_dir = self.xdg / "omafocus"
        state_file = state_dir / "state.json"
        # Simulate a hand-pretty-printed state file (regular, owned, 0600).
        state_file.write_bytes(pretty)
        state_file.chmod(0o600)
        result = self.run_helper("read")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, b'{"version":2,"task":"two lines"}\n')
        self.assertEqual(result.stdout.count(b"\n"), 1)

        legacy = self.legacy_path()
        legacy.write_bytes(pretty)
        legacy.chmod(0o644)
        result = self.run_helper("read-legacy")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, b'{"version":2,"task":"two lines"}\n')

        state_file.write_bytes(b'{"not":"closed')
        state_file.chmod(0o600)
        result = self.run_helper("read")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
if __name__ == "__main__":
    unittest.main()
