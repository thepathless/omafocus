import contextlib
import importlib.machinery
import importlib.util
import io
import json
import math
import os
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "bin" / "omafocus-audio"


def load_helper():
    loader = importlib.machinery.SourceFileLoader("omafocus_audio", str(HELPER))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


mod = load_helper()


def wait_until(predicate, timeout=3.0):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(0.02)
    return predicate()


def wait_pid_gone(pid, timeout=3.0):
    return wait_until(lambda: not pid_alive(pid), timeout)


def pid_alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    try:
        with open("/proc/%d/stat" % pid, "rb") as fh:
            data = fh.read(4096)
    except OSError:
        return False
    end = data.rfind(b")")
    if end >= 0:
        parts = data[end + 2:].split()
        if parts and parts[0] == b"Z":
            return False
    return True


def make_fake_player(directory):
    log = Path(directory) / "player.log"
    script = Path(directory) / "fake-mpv"
    script.write_text(
        "#!/bin/sh\n"
        "printf '%%s\\t%%s\\n' \"$$\" \"$*\" >> '%s'\n"
        "while :; do sleep 1; done\n" % (log,)
    )
    script.chmod(0o755)
    return script, log


def read_log_lines(log):
    try:
        text = log.read_text()
    except OSError:
        return []
    return [line for line in text.splitlines() if line]


def log_pids(lines):
    pids = []
    for line in lines:
        try:
            pids.append(int(line.split("\t", 1)[0]))
        except (ValueError, IndexError):
            pass
    return pids


def make_sounds(directory, names=("rain", "cafe")):
    sounds = Path(directory) / "sounds"
    sounds.mkdir()
    for name in names:
        (sounds / (name + ".ogg")).write_bytes(b"fake-ogg")
    return sounds


def make_stream_ipc_player(directory):
    log = Path(directory) / "stream-player.log"
    script = Path(directory) / "stream-mpv"
    script.write_text(
        "#!/usr/bin/python3\n"
        "import json, os, socket, sys, time\n"
        "log = %r\n" % str(log) + "ipc = None\n"
        "for arg in sys.argv[1:]:\n"
        "    if arg.startswith('--input-ipc-server='):\n"
        "        ipc = arg.split('=', 1)[1]\n"
        "with open(log, 'a') as fh:\n"
        "    fh.write('%d\\t%s\\n' % (os.getpid(), ' '.join(sys.argv[1:])))\n"
        "srv = None\n"
        "if ipc:\n"
        "    try:\n"
        "        os.unlink(ipc)\n"
        "    except OSError:\n"
        "        pass\n"
        "    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)\n"
        "    srv.bind(ipc)\n"
        "    srv.listen(8)\n"
        "    srv.settimeout(0.1)\n"
        "while True:\n"
        "    if srv is not None:\n"
        "        try:\n"
        "            conn, _ = srv.accept()\n"
        "        except socket.timeout:\n"
        "            conn = None\n"
        "        except OSError:\n"
        "            conn = None\n"
        "        if conn is not None:\n"
        "            conn.settimeout(0.1)\n"
        "            data = b''\n"
        "            try:\n"
        "                while True:\n"
        "                    chunk = conn.recv(4096)\n"
        "                    if not chunk:\n"
        "                        break\n"
        "                    data += chunk\n"
        "                    if b'\\n' in data:\n"
        "                        break\n"
        "            except socket.timeout:\n"
        "                pass\n"
        "            conn.close()\n"
        "            try:\n"
        "                obj = json.loads(data.decode('utf-8').splitlines()[0])\n"
        "                with open(log + '.ipc', 'a') as fh:\n"
        "                    fh.write(json.dumps(obj) + '\\n')\n"
        "            except Exception:\n"
        "                pass\n"
        "    time.sleep(0.01)\n"
    )
    script.chmod(0o755)
    return script, log


class PureFunctionTests(unittest.TestCase):
    def test_normalize_valid_message(self):
        state = mod.normalize_message(
            {
                "master": 60,
                "muted": False,
                "sounds": {"rain": 70, "cafe": 40, "summer-night": 25},
                "unknown": {"ignored": True},
            }
        )
        self.assertEqual(
            state,
            {
                "master": 60,
                "muted": False,
                "sounds": {"rain": 70, "cafe": 40, "summer-night": 25},
            },
        )

    def test_normalize_rejects_non_objects(self):
        for value in (None, [], "text", 42, True):
            self.assertIsNone(mod.normalize_message(value))

    def test_normalize_master_and_muted(self):
        self.assertEqual(
            mod.normalize_message({"master": 180, "muted": True, "sounds": {}}),
            {"master": 100, "muted": True, "sounds": {}},
        )
        self.assertEqual(
            mod.normalize_message({"master": -5, "muted": "yes", "sounds": {}}),
            {"master": 0, "muted": False, "sounds": {}},
        )
        for bad in (math.nan, math.inf, -math.inf, True, "50", None):
            state = mod.normalize_message({"master": bad, "sounds": {}})
            self.assertEqual(state["master"], 0)
        state = mod.normalize_message({"missing": 1})
        self.assertEqual(state, {"master": 0, "muted": False, "sounds": {}})
        self.assertEqual(
            mod.normalize_message({"master": 55.5, "muted": 1, "sounds": {}}),
            {"master": 55.5, "muted": False, "sounds": {}},
        )

    def test_normalize_sound_entries(self):
        state = mod.normalize_message(
            {
                "master": 50,
                "muted": False,
                "sounds": {
                    "rain": 150,
                    "cafe": -10,
                    "../evil": 50,
                    "a/b": 50,
                    "Rain": 50,
                    "a.b": 50,
                    "": 50,
                    "x" * 33: 50,
                    "badbool": True,
                    "badstr": "50",
                    "badnan": math.nan,
                    "badinf": math.inf,
                    "ok_id-9": 10,
                    1: 20,
                },
            }
        )
        self.assertEqual(
            state["sounds"],
            {"rain": 100, "cafe": 0, "ok_id-9": 10},
        )
        self.assertEqual(
            mod.normalize_message({"master": 50, "sounds": ["rain"]})["sounds"], {}
        )

    def test_effective_volume(self):
        self.assertEqual(mod.effective_volume(70, 60), 42)
        self.assertEqual(mod.effective_volume(100, 100), 100)
        self.assertEqual(mod.effective_volume(33, 33), 11)
        self.assertEqual(mod.effective_volume(1, 1), 1)
        self.assertEqual(mod.effective_volume(0.1, 100), 1)
        self.assertEqual(mod.effective_volume(0, 100), 0)
        self.assertEqual(mod.effective_volume(50, 0), 0)
        self.assertEqual(mod.effective_volume(50, 100, muted=True), 0)
        self.assertEqual(mod.effective_volume(-5, 100), 0)

    def test_marker_and_command_building(self):
        self.assertEqual(mod.marker_for(1000, "rain"), "omafocus-audio-1000-rain")
        cmd = mod.build_mpv_command(
            "rain", 42, "/sounds/rain.ogg", mpv="/usr/bin/mpv", uid=1000
        )
        self.assertEqual(
            cmd,
            [
                "/usr/bin/mpv",
                "--no-video",
                "--no-terminal",
                "--really-quiet",
                "--loop-file=inf",
                "--volume=42",
                "--title=omafocus-audio-1000-rain",
                "--",
                "/sounds/rain.ogg",
            ],
        )
        default_cmd = mod.build_mpv_command("cafe", 7, "/s/cafe.ogg")
        self.assertEqual(default_cmd[0], mod.MPV)
        self.assertEqual(
            default_cmd[6], "--title=" + mod.marker_for(mod.UID, "cafe")
        )
        self.assertEqual(default_cmd[7:], ["--", "/s/cafe.ogg"])
        ipc_cmd = mod.build_mpv_command(
            "rain", 42, "/sounds/rain.ogg", mpv="/usr/bin/mpv", uid=1000, ipc_path="/tmp/rain.sock"
        )
        self.assertIn("--input-ipc-server=/tmp/rain.sock", ipc_cmd)
        self.assertEqual(ipc_cmd[-2:], ["--", "/sounds/rain.ogg"])

    def test_stale_argv_matching(self):
        root = "/srv/omafocus-sounds"
        argv = [
            "/usr/bin/mpv",
            "--no-video",
            "--loop-file=inf",
            "--title=omafocus-audio-1000-rain",
            "--",
            root + "/rain.ogg",
        ]
        self.assertTrue(
            mod.is_stale_argv(argv, 1000, root, mpv="/usr/bin/mpv")
        )
        self.assertFalse(
            mod.is_stale_argv(argv, 1001, root, mpv="/usr/bin/mpv")
        )
        self.assertFalse(
            mod.is_stale_argv(argv, 1000, root, mpv="/usr/local/bin/mpv")
        )
        self.assertEqual(mod.marker_sound_id(argv, 1000), "rain")
        self.assertEqual(
            mod.marker_sound_id(["x", "omafocus-audio-7-cafe"], 7), "cafe"
        )
        self.assertIsNone(mod.marker_sound_id(["x", "omafocus-audio-7-BAD"], 7))
        self.assertIsNone(mod.marker_sound_id(["x", "omafocus-audio-7-../x"], 7))
        self.assertFalse(
            mod.is_stale_argv(
                argv[:-1] + ["/etc/passwd"], 1000, root, mpv="/usr/bin/mpv"
            )
        )
        self.assertFalse(
            mod.is_stale_argv(
                argv[:-1] + [root + "-other/rain.ogg"],
                1000,
                root,
                mpv="/usr/bin/mpv",
            )
        )
        self.assertFalse(
            mod.is_stale_argv(
                ["/bin/sh"] + argv[1:], 1000, root, mpv="/usr/bin/mpv"
            )
        )
        self.assertFalse(
            mod.is_stale_argv(
                [argv[0], "--", root + "/rain.ogg"],
                1000,
                root,
                mpv="/usr/bin/mpv",
            )
        )

    def test_path_containment_and_symlinks(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "sounds"
            root.mkdir()
            real = root / "rain.ogg"
            real.write_bytes(b"x")
            (root / "dir.ogg").mkdir()
            ln_safe = root / "safe.ogg"
            ln_safe.symlink_to(real)
            outside = Path(tmp) / "outside.ogg"
            outside.write_bytes(b"secret")
            ln_escape = root / "escape.ogg"
            ln_escape.symlink_to(outside)
            link_root = Path(tmp) / "soundlink"
            link_root.symlink_to(root, target_is_directory=True)

            self.assertEqual(
                mod.resolve_sound_path(root, "rain"), os.path.realpath(real)
            )
            self.assertEqual(
                mod.resolve_sound_path(link_root, "rain"), os.path.realpath(real)
            )
            self.assertEqual(
                mod.resolve_sound_path(root, "safe"), os.path.realpath(real)
            )
            self.assertIsNone(mod.resolve_sound_path(root, "escape"))
            for sound_id in (
                "../outside",
                "..",
                "/etc/passwd",
                "Rain",
                "a" * 33,
                "a/b",
                "",
            ):
                self.assertIsNone(mod.resolve_sound_path(root, sound_id))
            self.assertIsNone(mod.resolve_sound_path(root, "dir"))
            self.assertIsNone(mod.resolve_sound_path(root, "missing"))
            self.assertIsNone(mod.resolve_sound_path(Path(tmp) / "nope", "rain"))

    def test_read_bounded_line(self):
        limit = mod.MAX_LINE
        valid = b'{"master": 50}\n'
        oversized = b"a" * (limit + 1) + b"\n"
        stream = io.BytesIO(oversized + valid)
        self.assertIs(mod.read_bounded_line(stream), False)
        self.assertEqual(mod.read_bounded_line(stream), valid)
        self.assertIsNone(mod.read_bounded_line(stream))

        exactly = b"b" * (limit - 1) + b"\n"
        stream = io.BytesIO(exactly)
        self.assertEqual(mod.read_bounded_line(stream), exactly)
        self.assertIsNone(mod.read_bounded_line(stream))

        no_newline_over = b"c" * (limit + 5)
        stream = io.BytesIO(no_newline_over)
        self.assertIs(mod.read_bounded_line(stream), False)
        self.assertIsNone(mod.read_bounded_line(stream))

    def test_process_line_ignores_bad_lines(self):
        class Recorder:
            def __init__(self):
                self.states = []

            def sync(self, state):
                self.states.append(state)

        rec = Recorder()
        mod.process_line(b"not json\n", rec)
        mod.process_line(b"\xff\xfe\n", rec)
        mod.process_line(b"[1, 2]\n", rec)
        mod.process_line(
            b'{"master": 60, "muted": false, "sounds": {"rain": 70}, "x": 1}\n',
            rec,
        )
        self.assertEqual(
            rec.states,
            [{"master": 60, "muted": False, "sounds": {"rain": 70}}],
        )

    def test_missing_mpv_exits_1_with_short_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            old_mpv = mod.MPV
            mod.MPV = os.path.join(tmp, "missing-mpv")
            try:
                stderr = io.StringIO()
                with contextlib.redirect_stderr(stderr):
                    rc = mod.main([tmp])
            finally:
                mod.MPV = old_mpv
            self.assertEqual(rc, 1)
            lines = stderr.getvalue().strip().splitlines()
            self.assertEqual(len(lines), 1)
            self.assertIn("mpv", lines[0])


class SyncEngineTests(unittest.TestCase):
    def test_sync_reconciles_start_stop_and_local_volume_via_ipc(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp)
            fake, log = make_stream_ipc_player(tmp)
            engine = mod.AudioEngine(str(sounds), mpv=str(fake))
            try:
                state = mod.normalize_message(
                    {
                        "master": 60,
                        "muted": False,
                        "sounds": {"rain": 70, "cafe": 40},
                    }
                )
                engine.sync(state)
                self.assertEqual(set(engine.children), {"rain", "cafe"})
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 2))
                lines = read_log_lines(log)
                joined = "\n".join(lines)
                self.assertIn("--volume=42", joined)
                self.assertIn("--volume=24", joined)
                self.assertIn("--input-ipc-server=", joined)
                self.assertIn(
                    "--title=omafocus-audio-%d-rain" % mod.UID, joined
                )
                for entry in engine.children.values():
                    self.assertTrue(wait_until(lambda: os.path.exists(entry["ipc"])))
                pids_before = {
                    sid: entry["proc"].pid for sid, entry in engine.children.items()
                }
                log_count = len(lines)

                engine.sync(
                    mod.normalize_message(
                        {
                            "master": 60,
                            "muted": False,
                            "sounds": {"rain": 70, "cafe": 40},
                        }
                    )
                )
                time.sleep(0.2)
                self.assertEqual(len(read_log_lines(log)), log_count)
                self.assertEqual(
                    {sid: e["proc"].pid for sid, e in engine.children.items()},
                    pids_before,
                )

                engine.sync(
                    mod.normalize_message(
                        {
                            "master": 60,
                            "muted": False,
                            "sounds": {"rain": 80, "cafe": 40},
                        }
                    )
                )
                self.assertEqual(engine.children["rain"]["proc"].pid, pids_before["rain"])
                self.assertEqual(len(read_log_lines(log)), log_count)
                ipc_log = Path(str(log) + ".ipc")
                self.assertTrue(wait_until(
                    lambda: ipc_log.exists()
                    and '"volume", 48' in ipc_log.read_text()
                ))
                self.assertEqual(engine.children["rain"]["volume"], 48)
                self.assertEqual(engine.children["cafe"]["proc"].pid, pids_before["cafe"])
                log_count = len(read_log_lines(log))

                engine.sync(
                    mod.normalize_message(
                        {
                            "master": 60,
                            "muted": False,
                            "sounds": {"rain": 80},
                        }
                    )
                )
                self.assertEqual(set(engine.children), {"rain"})
                self.assertTrue(wait_pid_gone(pids_before["cafe"]))
                self.assertEqual(len(read_log_lines(log)), log_count)

                engine.sync(
                    mod.normalize_message(
                        {
                            "master": 60,
                            "muted": True,
                            "sounds": {"rain": 80},
                        }
                    )
                )
                self.assertEqual(engine.children, {})
                self.assertTrue(wait_pid_gone(pids_before["rain"]))
                self.assertEqual(len(read_log_lines(log)), log_count)

                engine.sync(
                    mod.normalize_message(
                        {
                            "master": 0,
                            "muted": False,
                            "sounds": {"rain": 80},
                        }
                    )
                )
                self.assertEqual(engine.children, {})
            finally:
                engine.stop_all()

    def test_volume_change_retries_ipc_without_restarting(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            fake, log = make_fake_player(tmp)
            old_send = mod.send_mpv_volume
            attempts = []
            def flaky(path, volume, timeout=0.25):
                attempts.append((path, volume))
                return len(attempts) >= 3
            mod.send_mpv_volume = flaky
            engine = mod.AudioEngine(str(sounds), mpv=str(fake))
            try:
                before = mod.normalize_message(
                    {"master": 60, "muted": False, "sounds": {"rain": 70}}
                )
                after = mod.normalize_message(
                    {"master": 60, "muted": False, "sounds": {"rain": 80}}
                )
                engine.sync(before)
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                pid = engine.children["rain"]["proc"].pid
                self.assertEqual(engine.children["rain"]["volume"], 42)

                engine.sync(after)
                self.assertEqual(engine.children["rain"]["proc"].pid, pid)
                self.assertEqual(engine.children["rain"]["volume"], 42)
                self.assertEqual(engine.children["rain"]["pending_volume"], 48)
                self.assertTrue(engine.has_pending_volumes())
                self.assertEqual(len(read_log_lines(log)), 1)

                engine.retry_volumes()
                self.assertEqual(engine.children["rain"]["volume"], 42)
                self.assertEqual(len(attempts), 2)

                engine.sync(before)
                self.assertFalse(engine.has_pending_volumes())
                self.assertEqual(engine.children["rain"]["volume"], 42)
                engine.retry_volumes()
                self.assertEqual(len(attempts), 2)

                engine.sync(after)
                self.assertEqual(engine.children["rain"]["volume"], 48)
                self.assertFalse(engine.has_pending_volumes())
                self.assertEqual(engine.children["rain"]["proc"].pid, pid)
                self.assertEqual(attempts[-1][1], 48)
                self.assertEqual(len(read_log_lines(log)), 1)
            finally:
                engine.stop_all()
                mod.send_mpv_volume = old_send

    def test_pending_volume_falls_back_to_restart_after_ipc_timeout(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            fake, log = make_fake_player(tmp)
            old_send = mod.send_mpv_volume
            old_timeout = mod.IPC_FALLBACK_TIMEOUT
            mod.send_mpv_volume = lambda *args, **kwargs: False
            mod.IPC_FALLBACK_TIMEOUT = 0.05
            engine = mod.AudioEngine(str(sounds), mpv=str(fake))
            try:
                before = mod.normalize_message(
                    {"master": 60, "muted": False, "sounds": {"rain": 70}}
                )
                after = mod.normalize_message(
                    {"master": 60, "muted": False, "sounds": {"rain": 80}}
                )
                engine.sync(before)
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                pid = engine.children["rain"]["proc"].pid
                self.assertEqual(engine.children["rain"]["volume"], 42)
                engine.sync(after)
                self.assertEqual(engine.children["rain"]["pending_volume"], 48)
                self.assertEqual(len(read_log_lines(log)), 1)
                time.sleep(0.08)
                engine.retry_volumes()
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 2))
                entry = engine.children["rain"]
                self.assertNotEqual(entry["proc"].pid, pid)
                self.assertEqual(entry["volume"], 48)
                self.assertIsNone(entry["pending_volume"])
                self.assertFalse(engine.has_pending_volumes())
                self.assertIn("--volume=48", "\n".join(read_log_lines(log)))
            finally:
                engine.stop_all()
                mod.send_mpv_volume = old_send
                mod.IPC_FALLBACK_TIMEOUT = old_timeout

    def test_spawn_failure_emits_standard_stopped_failure(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            engine = mod.AudioEngine(str(sounds), mpv=os.path.join(tmp, "missing-mpv"))
            with tempfile.TemporaryFile() as captured:
                saved = os.dup(2)
                try:
                    os.dup2(captured.fileno(), 2)
                    engine.sync(
                        mod.normalize_message(
                            {"master": 60, "muted": False, "sounds": {"rain": 70}}
                        )
                    )
                finally:
                    os.dup2(saved, 2)
                    os.close(saved)
                captured.seek(0)
                text = captured.read().decode("utf-8", "replace")
            engine.stop_all()
            self.assertEqual(engine.children, {})
            self.assertIn("sound rain stopped (exit 127)", text)

    def test_run_loop_retries_pending_volume_without_restarting(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            fake, log = make_stream_ipc_player(tmp)
            old_send = mod.send_mpv_volume
            old_mpv = mod.MPV
            mod.MPV = str(fake)
            state = {"calls": 0}
            def flaky(ipc, volume, timeout=0.25):
                state["calls"] += 1
                if state["calls"] <= 2:
                    return False
                return old_send(ipc, volume, timeout)
            mod.send_mpv_volume = flaky
            read_fd, write_fd = os.pipe()
            stream = os.fdopen(read_fd, "rb")
            result = {}
            def target():
                try:
                    result["rc"] = mod.run(str(sounds), stream=stream, cleanup_stale=False)
                except BaseException as exc:  # pragma: no cover - diagnostic
                    result["error"] = exc
            thread = threading.Thread(target=target)
            thread.start()
            pids = []
            try:
                os.write(write_fd, b'{"master": 100, "muted": false, "sounds": {"rain": 50}}\n')
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                pids = log_pids(read_log_lines(log))
                self.assertEqual(len(pids), 1)
                os.write(write_fd, b'{"master": 100, "muted": false, "sounds": {"rain": 80}}\n')
                ipc_log = Path(str(log) + ".ipc")
                self.assertTrue(wait_until(
                    lambda: ipc_log.exists()
                    and '"volume", 80' in ipc_log.read_text()
                ))
                self.assertEqual(log_pids(read_log_lines(log)), pids)
                self.assertGreaterEqual(state["calls"], 3)
            finally:
                os.close(write_fd)
                thread.join(5)
                stream.close()
                mod.send_mpv_volume = old_send
                mod.MPV = old_mpv
            self.assertFalse(thread.is_alive())
            self.assertEqual(result.get("rc"), 0)
            self.assertTrue(wait_pid_gone(pids[0]))

    def test_run_kills_children_on_eof_in_process(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            fake, log = make_fake_player(tmp)
            old_mpv = mod.MPV
            mod.MPV = str(fake)
            read_fd, write_fd = os.pipe()
            stream = os.fdopen(read_fd, "rb")
            result = {}

            def target():
                try:
                    result["rc"] = mod.run(
                        str(sounds), stream=stream, cleanup_stale=False
                    )
                except BaseException as exc:  # pragma: no cover - diagnostic
                    result["error"] = exc

            thread = threading.Thread(target=target)
            thread.start()
            try:
                os.write(
                    write_fd,
                    b'{"master": 100, "muted": false, "sounds": {"rain": 50}}\n',
                )
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                pids = log_pids(read_log_lines(log))
                self.assertEqual(len(pids), 1)
                self.assertTrue(pid_alive(pids[0]))
            finally:
                os.close(write_fd)
                thread.join(5)
                stream.close()
                mod.MPV = old_mpv
            self.assertFalse(thread.is_alive())
            self.assertNotIn("error", result)
            self.assertEqual(result.get("rc"), 0)
            self.assertTrue(wait_pid_gone(pids[0]))


class SupervisionTests(unittest.TestCase):
    def test_dead_player_is_reported_on_stderr(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            log = Path(tmp) / "exit-player.log"
            script = Path(tmp) / "exit-mpv"
            script.write_text(
                "#!/bin/sh\n"
                "printf '%%s\\t%%s\\n' \"$$\" \"$*\" >> '%s'\n"
                "exit 3\n" % (log,)
            )
            script.chmod(0o755)
            old_mpv = mod.MPV
            mod.MPV = str(script)
            read_fd, write_fd = os.pipe()
            err_fd, err_write_fd = os.pipe()
            old_stderr = os.dup(2)
            os.dup2(err_write_fd, 2)
            stream = os.fdopen(read_fd, "rb")
            result = {}
            write_fd = write_fd
            def target():
                try:
                    result["rc"] = mod.run(str(sounds), stream=stream, cleanup_stale=False)
                except BaseException as exc:
                    result["error"] = exc
            thread = threading.Thread(target=target)
            thread.start()
            try:
                os.write(write_fd, b'{"master":100,"muted":false,"sounds":{"rain":50}}\n')
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                time.sleep(0.7)
                os.close(write_fd)
                write_fd = -1
                thread.join(4)
                os.close(err_write_fd)
                err_write_fd = -1
                os.dup2(old_stderr, 2)
                os.close(old_stderr)
                old_stderr = -1
                err_text = os.read(err_fd, 4096).decode("utf-8", "replace")
            finally:
                if write_fd >= 0:
                    try:
                        os.close(write_fd)
                    except OSError:
                        pass
                if err_write_fd >= 0:
                    os.close(err_write_fd)
                if old_stderr >= 0:
                    os.dup2(old_stderr, 2)
                    os.close(old_stderr)
                try:
                    stream.close()
                except OSError:
                    pass
                os.close(err_fd)
                mod.MPV = old_mpv
            self.assertFalse(thread.is_alive())
            self.assertEqual(result.get("rc"), 0)
            self.assertIn("sound rain stopped (exit 3)", err_text)


class SubprocessTests(unittest.TestCase):
    def _prepare(self, tmp):
        sounds = make_sounds(tmp, names=("rain",))
        fake, log = make_fake_player(tmp)
        helper = Path(tmp) / "omafocus-audio"
        source = HELPER.read_text()
        needle = 'MPV = "/usr/bin/mpv"'
        self.assertIn(needle, source)
        helper.write_text(source.replace(needle, "MPV = %r" % str(fake), 1))
        helper.chmod(0o755)
        return sounds, fake, log, helper

    def test_eof_kills_fake_children_and_exits_zero(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds, fake, log, helper = self._prepare(tmp)
            proc = subprocess.Popen(
                [sys.executable, "-I", "-S", str(helper), str(sounds)],
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
            try:
                proc.stdin.write(
                    b'{"master": 100, "muted": false, "sounds": {"rain": 50}}\n'
                )
                proc.stdin.flush()
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                pids = log_pids(read_log_lines(log))
                self.assertEqual(len(pids), 1)
                self.assertTrue(pid_alive(pids[0]))
                proc.stdin.close()
                rc = proc.wait(timeout=5)
                stdout = proc.stdout.read()
                stderr = proc.stderr.read()
                self.assertEqual(rc, 0)
                self.assertEqual(stdout, b"")
                self.assertEqual(stderr, b"")
                self.assertTrue(wait_pid_gone(pids[0]))
            finally:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait()
                proc.stdout.close()
                proc.stderr.close()

    def test_sigterm_kills_fake_children_and_exits_zero(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds, fake, log, helper = self._prepare(tmp)
            proc = subprocess.Popen(
                [sys.executable, "-I", "-S", str(helper), str(sounds)],
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
            try:
                proc.stdin.write(
                    b'{"master": 100, "muted": false, "sounds": {"rain": 50}}\n'
                )
                proc.stdin.flush()
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                pids = log_pids(read_log_lines(log))
                self.assertEqual(len(pids), 1)
                proc.send_signal(signal.SIGTERM)
                rc = proc.wait(timeout=5)
                self.assertEqual(rc, 0)
                self.assertEqual(proc.stdout.read(), b"")
                self.assertTrue(wait_pid_gone(pids[0]))
            finally:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait()
                if not proc.stdin.closed:
                    proc.stdin.close()
                proc.stdout.close()
                proc.stderr.close()



class StreamTests(unittest.TestCase):
    def test_normalize_streams_and_url_validation(self):
        url = "https://www.youtube.com/watch?v=jfKfPfyJRdk"
        state = mod.normalize_message({
            "master": 60, "muted": False,
            "sounds": {"yt1": 50, "rain": 20},
            "streams": {
                "yt1": url,
                "yt2": "https://example.com/watch?v=jfKfPfyJRdk",
                "yt3": "javascript:alert(1)",
                "yt4": "https://www.youtube.com/watch?v=bad",
            },
        })
        self.assertEqual(state["streams"], {"yt1": url})
        self.assertEqual(state["sounds"], {"yt1": 50, "rain": 20})
        plain = mod.normalize_message({"master": 60, "muted": False, "sounds": {}})
        self.assertNotIn("streams", plain)

    def test_stream_mpv_command_and_stale_detection(self):
        url = "https://www.youtube.com/watch?v=jfKfPfyJRdk"
        cmd = mod.build_mpv_command("yt1", 42, url, mpv="/usr/bin/mpv", uid=1000, stream=True)
        self.assertEqual(cmd[0], "/usr/bin/mpv")
        self.assertIn("--ytdl=yes", cmd)
        self.assertIn("--ytdl-format=bestaudio/best", cmd)
        self.assertNotIn("--loop-file=inf", cmd)
        self.assertEqual(cmd[-2:], ["--", url])
        self.assertTrue(mod.is_stale_argv(cmd, 1000, "/srv/none", mpv="/usr/bin/mpv"))
        self.assertFalse(mod.is_stale_argv(cmd[:-1] + ["https://evil.example/x"], 1000, "/srv/none", mpv="/usr/bin/mpv"))

    def test_engine_spawns_stream_without_local_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp)
            fake, log = make_fake_player(tmp)
            old_mpv = mod.MPV
            mod.MPV = str(fake)
            engine = mod.AudioEngine(str(sounds))
            try:
                state = mod.normalize_message({
                    "master": 100, "muted": False,
                    "sounds": {"yt1": 60},
                    "streams": {"yt1": "https://www.youtube.com/watch?v=jfKfPfyJRdk"},
                })
                engine.sync(state)
                self.assertEqual(set(engine.children), {"yt1"})
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                joined = "\n".join(read_log_lines(log))
                self.assertIn("--ytdl=yes", joined)
                self.assertIn("https://www.youtube.com/watch?v=jfKfPfyJRdk", joined)
                engine.stop_all()
                self.assertEqual(engine.children, {})
            finally:
                mod.MPV = old_mpv

    def test_stream_volume_uses_ipc_without_restarting(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp)
            fake, log = make_stream_ipc_player(tmp)
            engine = mod.AudioEngine(str(sounds), mpv=str(fake))
            try:
                build = mod.build_mpv_command(
                    "yt1", 42, "https://www.youtube.com/watch?v=jfKfPfyJRdk",
                    mpv=str(fake), uid=1000, stream=True, ipc_path="/tmp/x.sock",
                )
                self.assertIn("--input-ipc-server=/tmp/x.sock", build)
                engine.sync(mod.normalize_message({
                    "master": 100, "muted": False,
                    "sounds": {"yt1": 60},
                    "streams": {"yt1": "https://www.youtube.com/watch?v=jfKfPfyJRdk"},
                }))
                self.assertEqual(set(engine.children), {"yt1"})
                entry = engine.children["yt1"]
                self.assertTrue(wait_until(lambda: os.path.exists(entry["ipc"])))
                self.assertTrue(wait_until(lambda: len(read_log_lines(log)) >= 1))
                old_pid = entry["proc"].pid
                engine.sync(mod.normalize_message({
                    "master": 100, "muted": False,
                    "sounds": {"yt1": 80},
                    "streams": {"yt1": "https://www.youtube.com/watch?v=jfKfPfyJRdk"},
                }))
                self.assertEqual(engine.children["yt1"]["proc"].pid, old_pid)
                self.assertEqual(len(read_log_lines(log)), 1)
                ipc_log = Path(str(log) + ".ipc")
                self.assertTrue(wait_until(lambda: ipc_log.exists() and ipc_log.read_text().strip() != ""))
                self.assertEqual(
                    json.loads(ipc_log.read_text().splitlines()[-1]),
                    {"command": ["set_property", "volume", 80]},
                )
                self.assertEqual(engine.children["yt1"]["volume"], 80)
            finally:
                engine.stop_all()


class StaleGroupCleanupTests(unittest.TestCase):
    def test_signal_stale_kills_process_group_child(self):
        with tempfile.TemporaryDirectory() as tmp:
            child_file = Path(tmp) / "child.pid"
            proc = subprocess.Popen(
                ["/bin/sh", "-c", "sleep 30 & echo $! > %s; wait" % child_file],
                start_new_session=True,
            )
            try:
                self.assertTrue(wait_until(lambda: child_file.exists() and child_file.read_text().strip()))
                child_pid = int(child_file.read_text().strip())
                self.assertEqual(os.getpgid(child_pid), proc.pid)
                mod._signal_stale(proc.pid, signal.SIGTERM)
                proc.wait(timeout=2.0)
                self.assertTrue(wait_pid_gone(child_pid))
            finally:
                if proc.poll() is None:
                    try:
                        os.killpg(proc.pid, signal.SIGKILL)
                    except OSError:
                        pass
                    proc.wait(timeout=1.0)
                if child_file.exists() and child_file.read_text().strip():
                    try:
                        os.kill(int(child_file.read_text().strip()), signal.SIGKILL)
                    except OSError:
                        pass


class CleanupTests(unittest.TestCase):
    def test_cleanup_stale_ipc_dirs_removes_only_dead_private_owned_dirs(self):
        with tempfile.TemporaryDirectory() as tmp:
            dead = subprocess.Popen(["/bin/true"])
            dead.wait()
            stale = Path(tmp) / ("omafocus-audio-%d-abc" % dead.pid)
            stale.mkdir()
            stale.chmod(0o700)
            alive = Path(tmp) / ("omafocus-audio-%d-abc" % os.getpid())
            alive.mkdir()
            alive.chmod(0o700)
            loose = Path(tmp) / ("omafocus-audio-%d-loose" % dead.pid)
            loose.mkdir()
            loose.chmod(0o755)
            old = Path(tmp) / "omafocus-audio-legacy"
            old.mkdir(mode=0o700)
            old.chmod(0o700)
            os.utime(old, (time.time() - 2 * 86400, time.time() - 2 * 86400))
            recent = Path(tmp) / "omafocus-audio-recent"
            recent.mkdir(mode=0o700)
            recent.chmod(0o700)
            other = Path(tmp) / "unrelated-dir"
            other.mkdir()
            self.assertEqual(mod.cleanup_stale_ipc_dirs(tmp), 2)
            self.assertFalse(stale.exists())
            self.assertFalse(old.exists())
            self.assertTrue(alive.exists())
            self.assertTrue(loose.exists())
            self.assertTrue(recent.exists())
            self.assertTrue(other.exists())


class SpectrumTests(unittest.TestCase):
    def _tone(self, freq, amplitude=0.25, n=None):
        n = mod.SPECTRUM_FFT if n is None else n
        return [
            int(round(amplitude * 32767 * math.sin(2 * math.pi * freq * i / mod.SPECTRUM_RATE)))
            for i in range(n)
        ]

    def test_analyze_spectrum_maps_silence_and_tones(self):
        silence = mod.analyze_spectrum([0] * mod.SPECTRUM_FFT)
        self.assertEqual(len(silence), mod.SPECTRUM_BANDS)
        self.assertEqual(max(silence), 0.0)

        low = mod.analyze_spectrum(self._tone(80))
        mid = mod.analyze_spectrum(self._tone(440))
        high = mod.analyze_spectrum(self._tone(6000))
        low_peak = max(range(len(low)), key=lambda i: low[i])
        mid_peak = max(range(len(mid)), key=lambda i: mid[i])
        high_peak = max(range(len(high)), key=lambda i: high[i])
        self.assertLessEqual(low_peak, 3)
        self.assertGreater(max(mid), 0.5)
        self.assertTrue(8 <= mid_peak <= 11, "440 Hz tone should peak near the middle bands")
        self.assertGreater(max(high), 0.5)
        self.assertGreaterEqual(high_peak, 18)
        self.assertLess(low_peak, mid_peak)
        self.assertLess(mid_peak, high_peak)

    def test_spectrum_monitor_close_is_bounded_for_hung_capture(self):
        with tempfile.TemporaryDirectory() as tmp:
            fake = Path(tmp) / "hung-parec"
            fake.write_text("#!/usr/bin/env python3\nimport time\ntime.sleep(30)\n")
            fake.chmod(0o755)
            old_parec = mod.PAREC
            mod.PAREC = str(fake)
            monitor = mod.SpectrumMonitor()
            procs = []
            original_start = monitor._start_capture
            def tracked_start():
                proc = original_start()
                procs.append(proc)
                return proc
            monitor._start_capture = tracked_start
            captured = io.StringIO()
            try:
                with contextlib.redirect_stdout(captured):
                    monitor.set_active(True)
                    self.assertTrue(wait_until(lambda: len(procs) == 1, timeout=2.0))
                    time.sleep(0.15)
                    started = time.monotonic()
                    monitor.close()
                    elapsed = time.monotonic() - started
                self.assertLess(elapsed, 0.8)
                self.assertFalse(monitor._thread.is_alive())
                self.assertIsNotNone(procs[0].poll())
            finally:
                monitor.close()
                mod.PAREC = old_parec

    def test_spectrum_monitor_emits_bounded_json_and_zero_on_stop(self):
        with tempfile.TemporaryDirectory() as tmp:
            fake = Path(tmp) / "fake-parec"
            fake.write_text(
                "#!/usr/bin/env python3\n"
                "import math, sys, time\n"
                "n = 800\n"
                "phase = 0\n"
                "out = sys.stdout.buffer\n"
                "while True:\n"
                "    chunk = bytearray()\n"
                "    for _ in range(n):\n"
                "        v = int(round(0.25 * 32767 * math.sin(2 * math.pi * 440 * phase / 16000)))\n"
                "        phase += 1\n"
                "        chunk += int(v).to_bytes(2, 'little', signed=True)\n"
                "    out.write(chunk)\n"
                "    out.flush()\n"
                "    time.sleep(0.04)\n"
            )
            fake.chmod(0o755)
            old_parec = mod.PAREC
            mod.PAREC = str(fake)
            captured = io.StringIO()
            monitor = mod.SpectrumMonitor()
            try:
                with contextlib.redirect_stdout(captured):
                    monitor.set_active(True)
                    self.assertTrue(wait_until(lambda: len(captured.getvalue().splitlines()) >= 2, timeout=2.0))
                    monitor.set_active(False)
                    self.assertTrue(wait_until(
                        lambda: captured.getvalue().splitlines()
                        and all(v == 0 for v in json.loads(captured.getvalue().splitlines()[-1])["spectrum"]),
                        timeout=2.0,
                    ))
                    monitor.close()
            finally:
                monitor.close()
                mod.PAREC = old_parec

            lines = captured.getvalue().splitlines()
            self.assertGreaterEqual(len(lines), 3)
            parsed = [json.loads(line) for line in lines]
            for item in parsed:
                self.assertEqual(set(item), {"spectrum"})
                self.assertEqual(len(item["spectrum"]), mod.SPECTRUM_BANDS)
                self.assertTrue(all(isinstance(v, int) and 0 <= v <= 100 for v in item["spectrum"]))
            self.assertGreater(max(parsed[0]["spectrum"]), 20)
            self.assertTrue(all(v == 0 for v in parsed[-1]["spectrum"]))

    def test_helper_spectrum_flag_emits_json_and_zero_when_muted(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp, names=("rain",))
            fake_mpv = Path(tmp) / "fake-mpv"
            fake_mpv.write_text("#!/bin/sh\nwhile :; do sleep 1; done\n")
            fake_mpv.chmod(0o755)
            fake_parec = Path(tmp) / "fake-parec"
            fake_parec.write_text(
                "#!/usr/bin/env python3\n"
                "import math, sys, time\n"
                "out = sys.stdout.buffer\n"
                "phase = 0\n"
                "while True:\n"
                "    chunk = bytearray()\n"
                "    for _ in range(800):\n"
                "        v = int(round(0.25 * 32767 * math.sin(2 * math.pi * 440 * phase / 16000)))\n"
                "        phase += 1\n"
                "        chunk += v.to_bytes(2, 'little', signed=True)\n"
                "    out.write(chunk)\n"
                "    out.flush()\n"
                "    time.sleep(0.02)\n"
            )
            fake_parec.chmod(0o755)
            source = HELPER.read_text()
            source = source.replace('MPV = "/usr/bin/mpv"', "MPV = %r" % str(fake_mpv), 1)
            source = source.replace('PAREC = "/usr/bin/parec"', "PAREC = %r" % str(fake_parec), 1)
            helper = Path(tmp) / "omafocus-audio"
            helper.write_text(source)
            helper.chmod(0o755)
            proc = subprocess.Popen(
                [sys.executable, str(helper), str(sounds), "--spectrum"],
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
            seen = []
            try:
                proc.stdin.write(b'{"master":80,"muted":false,"sounds":{"rain":60}}\n')
                proc.stdin.flush()
                deadline = time.monotonic() + 5
                while time.monotonic() < deadline:
                    ready, _, _ = select.select([proc.stdout], [], [], 0.2)
                    if not ready:
                        continue
                    line = proc.stdout.readline()
                    if not line:
                        break
                    item = json.loads(line.decode("utf-8"))
                    self.assertEqual(set(item), {"spectrum"})
                    self.assertEqual(len(item["spectrum"]), mod.SPECTRUM_BANDS)
                    seen.append(item["spectrum"])
                    if max(item["spectrum"]) > 10:
                        break
                self.assertTrue(seen)
                self.assertGreater(max(seen[-1]), 10)
                proc.stdin.write(b'{"master":0,"muted":true,"sounds":{}}\n')
                proc.stdin.flush()
                zero_deadline = time.monotonic() + 3
                while time.monotonic() < zero_deadline:
                    ready, _, _ = select.select([proc.stdout], [], [], 0.2)
                    if not ready:
                        continue
                    line = proc.stdout.readline()
                    if not line:
                        break
                    item = json.loads(line.decode("utf-8"))
                    seen.append(item["spectrum"])
                    if all(v == 0 for v in item["spectrum"]):
                        break
                self.assertTrue(all(v == 0 for v in seen[-1]))
            finally:
                try:
                    proc.stdin.close()
                except OSError:
                    pass
                try:
                    proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    proc.terminate()
                    try:
                        proc.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        proc.kill()
                        proc.wait(timeout=2)
                for pipe in (proc.stdout, proc.stderr):
                    try:
                        pipe.close()
                    except OSError:
                        pass
            self.assertEqual(proc.returncode, 0)


if __name__ == "__main__":
    unittest.main()
