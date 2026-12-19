import contextlib
import importlib.machinery
import importlib.util
import io
import json
import math
import os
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
    def test_sync_reconciles_start_stop_and_volume_restart(self):
        with tempfile.TemporaryDirectory() as tmp:
            sounds = make_sounds(tmp)
            fake, log = make_fake_player(tmp)
            old_mpv = mod.MPV
            mod.MPV = str(fake)
            engine = mod.AudioEngine(str(sounds))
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
                self.assertIn(
                    "--title=omafocus-audio-%d-rain" % mod.UID, joined
                )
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
                self.assertTrue(
                    wait_until(lambda: len(read_log_lines(log)) >= log_count + 1)
                )
                new_lines = read_log_lines(log)[log_count:]
                self.assertEqual(len(new_lines), 1)
                self.assertIn("--volume=48", new_lines[0])
                self.assertIn("omafocus-audio-%d-rain" % mod.UID, new_lines[0])
                new_rain_pid = engine.children["rain"]["proc"].pid
                self.assertNotEqual(new_rain_pid, pids_before["rain"])
                self.assertTrue(wait_pid_gone(pids_before["rain"]))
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
                self.assertTrue(wait_pid_gone(new_rain_pid))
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
                mod.MPV = old_mpv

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


if __name__ == "__main__":
    unittest.main()
