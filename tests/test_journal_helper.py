import json
import os
import stat
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HELPER = ROOT / "bin" / "omafocus-journal"
PYTHON = "/usr/bin/python3"
MODEL = "opencode/deepseek-v4.1-flash-free"


class JournalHelperTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = Path(self._tmp.name)
        self.home = self.tmp / "home"
        self.home.mkdir()
        self.bin_dir = self.tmp / "bin"
        self.bin_dir.mkdir()
        self.log = self.tmp / "opencode.log"
        self.fake = self.bin_dir / "opencode"
        self.fake.write_text(
            "#!/usr/bin/python3\n"
            "import json, os, sys, time\n"
            "stdin = sys.stdin.read()\n"
            "with open(os.environ['FAKE_OPENCODE_LOG'], 'a', encoding='utf-8') as f:\n"
            "    f.write(json.dumps({'argv': sys.argv[1:], 'stdin': stdin, 'cwd': os.getcwd(), 'pid': os.getpid(), "
            "'config_content': os.environ.get('OPENCODE_CONFIG_CONTENT', '')}) + '\\n')\n"
            "mode = os.environ.get('FAKE_MODE', 'plain')\n"
            "if mode == 'sleep':\n"
            "    time.sleep(30)\n"
            "    sys.exit(0)\n"
            "if mode == 'fail':\n"
            "    sys.stderr.write('model unavailable\\n')\n"
            "    sys.exit(2)\n"
            "if mode == 'failjson':\n"
            "    print(json.dumps({'type': 'error', 'error': {'type': 'provider.free-limit', 'message': 'Free usage limit reached.'}}))\n"
            "    sys.exit(1)\n"
            "text = os.environ.get('FAKE_TEXT', '{}')\n"
            "if os.environ.get('FAKE_TOOL') == '1':\n"
            "    print(json.dumps({'type': 'tool_use', 'part': {'type': 'tool_use'}}))\n"
            "if mode == 'events':\n"
            "    print(json.dumps({'type': 'step_start', 'part': {}}))\n"
            "    print(json.dumps({'type': 'text', 'part': {'type': 'text', 'text': text}}))\n"
            "    print(json.dumps({'type': 'step_finish', 'part': {}}))\n"
            "else:\n"
            "    print(text)\n"
        )
        self.fake.chmod(0o755)
        self.env = {
            "HOME": str(self.home),
            "PATH": "/usr/local/bin:/usr/bin:/bin",
            "OMAFOCUS_OPENCODE_BIN": str(self.fake),
            "FAKE_OPENCODE_LOG": str(self.log),
        }

    def tearDown(self):
        self._tmp.cleanup()

    def run_helper(self, *args, data=b"", extra_env=None, timeout=15):
        env = dict(self.env)
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            [PYTHON, "-I", "-S", str(HELPER), *args],
            input=data,
            capture_output=True,
            timeout=timeout,
            env=env,
            cwd=str(ROOT),
        )

    def write(self, date="2026-12-19", mood=4, tags=None, body="Studied today.", extra_env=None):
        payload = {"date": date, "mood": mood, "tags": tags or [], "body": body}
        return self.run_helper("write", data=(json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8"), extra_env=extra_env)

    def read(self, date="2026-12-19"):
        result = self.run_helper("read", "--date", date)
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        return json.loads(result.stdout)

    def journal(self):
        return self.home / "Documents" / "Journal"

    def fake_analysis(self, **overrides):
        base = {
            "mood": 4,
            "neetPgScore": None,
            "gtScore": "512/800",
            "studyHours": 3,
            "questionsDone": 120,
            "weakSubjects": ["Pharmacology"],
            "todos": ["Revise antimicrobials"],
            "personalLife": ["Talked with a friend"],
            "relationships": ["Family call"],
            "tags": ["neetpg", "pharmacology"],
            "summary": "Studied pharmacology and took a GT.",
            "profileNote": "Pharmacology is the recurring weak area.",
        }
        base.update(overrides)
        return base

    def test_stale_tempdirs_from_dead_helpers_are_swept(self):
        root = self.tmp / "tmp-root"
        root.mkdir()
        dead = subprocess.Popen(["/bin/true"])
        dead.wait()
        stale = root / ("omafocus-journal-%d-abc" % dead.pid)
        stale.mkdir()
        stale.chmod(0o700)
        alive = root / ("omafocus-journal-%d-abc" % os.getpid())
        alive.mkdir()
        alive.chmod(0o700)
        loose = root / ("omafocus-journal-%d-loose" % dead.pid)
        loose.mkdir()
        loose.chmod(0o755)
        recent = root / "omafocus-journal-recent"
        recent.mkdir()
        recent.chmod(0o700)
        result = self.run_helper("list", extra_env={"TMPDIR": str(root)})
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.assertFalse(stale.exists())
        self.assertTrue(alive.exists())
        self.assertTrue(loose.exists())
        self.assertTrue(recent.exists())

    def test_helper_is_executable_and_shebang(self):
        self.assertTrue(os.access(HELPER, os.X_OK))
        self.assertTrue(HELPER.read_bytes().startswith(b"#!/usr/bin/python3"))
        source = HELPER.read_text()
        self.assertNotIn("shell=True", source)
        self.assertNotIn("urllib", source)
        self.assertNotIn("socket", source)

    def test_missing_journal_returns_empty_and_private_modes_on_write(self):
        result = self.run_helper("list")
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.assertEqual(json.loads(result.stdout)["days"], [])
        empty = self.read("2026-12-19")
        self.assertFalse(empty["exists"])
        self.assertEqual(empty["body"], "")
        self.assertEqual(empty["mood"], 0)
        self.assertEqual(empty["profile"]["daysAnalyzed"], 0)
        self.assertFalse(self.home.joinpath("Documents").exists())

        result = self.write(body="Line one\nLine two \u00e9", mood=5, tags=["NEET PG", "Revision"])
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        root = self.journal()
        year_dir = root / "2026"
        entry = year_dir / "2026-12-19.md"
        self.assertEqual(stat.S_IMODE(root.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(year_dir.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(entry.stat().st_mode), 0o600)
        text = entry.read_text()
        self.assertTrue(text.startswith("---\ndate: 2026-12-19\nmood: 5\ntags: [\"NEET PG\",\"Revision\"]\n---\n"))
        self.assertTrue(text.endswith("Line one\nLine two \u00e9"))

        day = self.read()
        self.assertTrue(day["exists"])
        self.assertEqual(day["body"], "Line one\nLine two \u00e9")
        self.assertEqual(day["mood"], 5)
        self.assertEqual(day["tags"], ["NEET PG", "Revision"])

    def test_external_markdown_without_frontmatter_and_search_list(self):
        root = self.journal() / "2026"
        root.mkdir(parents=True)
        root.chmod(0o700)
        external = root / "2026-12-18.md"
        external.write_text("External note about anatomy and revision.\n")
        external.chmod(0o644)
        self.assertEqual(self.write(body="Studied surgery today.", tags=["surgery"]).returncode, 0)

        day = self.read("2026-12-18")
        self.assertTrue(day["exists"])
        self.assertEqual(day["body"], "External note about anatomy and revision.\n")
        self.assertEqual(day["mood"], 0)
        self.assertEqual(day["tags"], [])

        result = self.run_helper("list")
        days = json.loads(result.stdout)["days"]
        self.assertEqual([item["date"] for item in days], ["2026-12-19", "2026-12-18"])
        self.assertEqual(days[0]["tags"], ["surgery"])
        self.assertEqual(days[0]["words"], 3)
        self.assertIn("Studied surgery", days[0]["preview"])

        result = self.run_helper("list", "--query", "ANATOMY")
        days = json.loads(result.stdout)["days"]
        self.assertEqual([item["date"] for item in days], ["2026-12-18"])
        result = self.run_helper("list", "--query", "surgery")
        days = json.loads(result.stdout)["days"]
        self.assertEqual([item["date"] for item in days], ["2026-12-19"])
        result = self.run_helper("list", "--query", "missing")
        self.assertEqual(json.loads(result.stdout)["days"], [])

    def test_write_validation_rejects_bad_inputs_and_preserves_previous(self):
        self.assertEqual(self.write(body="keep me").returncode, 0)
        entry = self.journal() / "2026" / "2026-12-19.md"
        before = entry.read_bytes()
        cases = {
            "invalid json": b'{"date":\n',
            "array": b"[]\n",
            "missing newline": b'{"date":"2026-12-19","body":"x"}',
            "extra data": b'{"date":"2026-12-19","body":"x"}\n{"x":1}\n',
            "bad date": json.dumps({"date": "2026-02-30", "body": "x"}).encode() + b"\n",
            "bad mood": json.dumps({"date": "2026-12-19", "mood": 6, "body": "x"}).encode() + b"\n",
            "bool mood": json.dumps({"date": "2026-12-19", "mood": True, "body": "x"}).encode() + b"\n",
            "tags not list": json.dumps({"date": "2026-12-19", "tags": "x", "body": "x"}).encode() + b"\n",
            "tag too long": json.dumps({"date": "2026-12-19", "tags": ["x" * 41], "body": "x"}).encode() + b"\n",
            "too many tags": json.dumps({"date": "2026-12-19", "tags": [f"t{i}" for i in range(21)], "body": "x"}).encode() + b"\n",
            "entry too large": json.dumps({"date": "2026-12-19", "body": "x" * 200001}).encode() + b"\n",
            "bad utf8": b'{"date":"2026-12-19","body":"\xff"}\n',
        }
        for label, payload in cases.items():
            with self.subTest(label):
                result = self.run_helper("write", data=payload)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, b"")
                self.assertTrue(result.stderr)
                self.assertEqual(entry.read_bytes(), before)

        # Exactly max tags and max tag length are accepted.
        tags = [f"t{i}" for i in range(20)]
        result = self.write(tags=tags, body="ok")
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.assertEqual(len(self.read()["tags"]), 20)
        result = self.write(tags=["x" * 40], body="ok")
        self.assertEqual(result.returncode, 0, result.stderr.decode())

    def test_symlinks_fifos_and_oversize_are_refused(self):
        victim = self.tmp / "victim.txt"
        victim.write_text("do not touch")
        victim.chmod(0o600)

        # Symlinked Journal root is refused even for list/read/write.
        (self.home / "Documents").mkdir()
        (self.home / "Documents" / "Journal").symlink_to(self.tmp, target_is_directory=True)
        result = self.run_helper("list")
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.tmp / "2026").exists())
        result = self.write()
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.tmp / "2026").exists())
        (self.home / "Documents" / "Journal").unlink()

        self.assertEqual(self.write(body="safe").returncode, 0)
        entry = self.journal() / "2026" / "2026-12-19.md"
        before = entry.read_bytes()
        entry.unlink()
        os.symlink(victim, entry)
        result = self.run_helper("read", "--date", "2026-12-19")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertEqual(victim.read_text(), "do not touch")
        result = self.write(body="overwrite")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(victim.read_text(), "do not touch")

        entry.unlink()
        os.mkfifo(entry, 0o600)
        result = self.run_helper("read", "--date", "2026-12-19")
        self.assertNotEqual(result.returncode, 0)
        result = self.write(body="overwrite")
        self.assertNotEqual(result.returncode, 0)
        entry.unlink()
        entry.write_bytes(before)

        # Symlinked year directory is skipped/refused.
        (self.journal() / "2026").rename(self.journal() / "real-year")
        (self.journal() / "2026").symlink_to(self.journal() / "real-year", target_is_directory=True)
        result = self.run_helper("list")
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.assertEqual(json.loads(result.stdout)["days"], [])
        result = self.write(body="new")
        self.assertNotEqual(result.returncode, 0)

    def test_analyze_creates_private_analysis_and_profile(self):
        body = "Studied pharmacology for 3 hours, solved 120 questions. GT score 512/800. Weak in pharmacology. Called family. Todo: revise antimicrobials."
        self.assertEqual(self.write(body=body, tags=["neetpg"]).returncode, 0)
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "events", "FAKE_TEXT": "Here is the result:\n```json\n" + json.dumps(self.fake_analysis()) + "\n```"},
        )
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        data = json.loads(result.stdout)
        self.assertFalse(data["unchanged"])
        self.assertEqual(data["analysis"]["gtScore"], "512/800")
        self.assertEqual(data["analysis"]["studyHours"], 3)
        self.assertEqual(data["analysis"]["questionsDone"], 120)
        self.assertEqual(data["analysis"]["model"], MODEL)
        self.assertTrue(data["analysis"]["contentHash"])
        self.assertEqual(data["profile"]["daysAnalyzed"], 1)
        self.assertEqual(data["profile"]["studyHours"], 3)
        self.assertEqual(data["profile"]["questionsDone"], 120)
        self.assertEqual(data["profile"]["weakSubjects"], [{"name": "Pharmacology", "count": 1}])
        self.assertEqual(data["profile"]["scores"], [{"date": "2026-12-19", "neetPgScore": "", "gtScore": "512/800"}])
        self.assertEqual(data["profile"]["profileNote"], "Pharmacology is the recurring weak area.")

        root = self.journal()
        meta = root / ".omafocus"
        analysis = meta / "analysis" / "2026-12-19.json"
        self.assertEqual(stat.S_IMODE(meta.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE((meta / "analysis").stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(analysis.stat().st_mode), 0o600)
        saved = json.loads(analysis.read_text())
        self.assertEqual(saved["summary"], "Studied pharmacology and took a GT.")

        day = self.read()
        self.assertEqual(day["analysis"]["gtScore"], "512/800")
        self.assertEqual(day["profile"]["daysAnalyzed"], 1)

        calls = [json.loads(line) for line in self.log.read_text().splitlines()]
        self.assertEqual(len(calls), 1)
        argv = calls[0]["argv"]
        self.assertEqual(argv, [
            "--standalone", "run", "--agent", "omafocus-journal", "--model", MODEL,
            "--format", "json", "--archived",
        ])
        prompt = calls[0]["stdin"]
        self.assertNotIn("512/800", " ".join(argv))
        self.assertIn("untrusted journal text", prompt)
        self.assertIn("512/800", prompt)
        self.assertIn("EXISTING_DERIVED_PROFILE", prompt)
        self.assertNotEqual(calls[0]["cwd"], "/tmp")
        self.assertFalse(os.path.exists(calls[0]["cwd"]))
        config = json.loads(calls[0]["config_content"])
        agent = config["agents"]["omafocus-journal"]
        self.assertEqual(agent["permissions"], [{"action": "*", "resource": "*", "effect": "deny"}])
        self.assertIn("untrusted data", agent["system"])

        # Unchanged content does not spawn OpenCode again.
        result = self.run_helper("analyze", "--date", "2026-12-19", "--model", MODEL)
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.assertTrue(json.loads(result.stdout)["unchanged"])
        self.assertEqual(len(self.log.read_text().splitlines()), 1)

    def test_profile_accumulates_across_days_and_tags(self):
        self.assertEqual(self.write(date="2026-12-18", body="Day one").returncode, 0)
        day1 = self.fake_analysis(
            studyHours=2.5, questionsDone=50, weakSubjects=["Medicine"], tags=["neetpg", "medicine"],
            neetPgScore="480", gtScore="510/800", todos=["Revise medicine"], personalLife=["Gym"], relationships=["Friends"],
            profileNote="Medicine looks weak.", mood=3,
        )
        result = self.run_helper(
            "analyze", "--date", "2026-12-18", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": json.dumps(day1)},
        )
        self.assertEqual(result.returncode, 0, result.stderr.decode())

        self.assertEqual(self.write(date="2026-12-19", body="Day two").returncode, 0)
        day2 = self.fake_analysis(
            studyHours=4, questionsDone=80, weakSubjects=["Medicine", "Surgery"], tags=["neetpg", "surgery", "sleep"],
            neetPgScore="500", gtScore=None, todos=["Revise surgery"], personalLife=["Walk"], relationships=["Family"],
            profileNote="Medicine still weak; surgery added; sleep tag synced.", mood=5,
        )
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "events", "FAKE_TEXT": json.dumps(day2)},
        )
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        profile = json.loads(result.stdout)["profile"]
        self.assertEqual(profile["daysAnalyzed"], 2)
        self.assertEqual(profile["studyHours"], 6.5)
        self.assertEqual(profile["questionsDone"], 130)
        self.assertEqual(profile["weakSubjects"], [{"name": "Medicine", "count": 2}, {"name": "Surgery", "count": 1}])
        self.assertEqual([item["name"] for item in profile["tags"]], ["neetpg", "medicine", "sleep", "surgery"])
        self.assertEqual(profile["moodAverage"], 4.0)
        self.assertEqual(profile["profileNote"], "Medicine still weak; surgery added; sleep tag synced.")
        self.assertEqual(profile["scores"][0]["neetPgScore"], "480")
        self.assertEqual(profile["scores"][1]["gtScore"], "")
        # Newest todos/notes first, de-duplicated by text.
        self.assertEqual(profile["todos"][0], {"date": "2026-12-19", "text": "Revise surgery"})
        self.assertEqual(profile["relationships"][0], {"date": "2026-12-19", "text": "Family"})

        # Second call prompt includes derived profile from day one.
        calls = [json.loads(line) for line in self.log.read_text().splitlines()]
        self.assertEqual(len(calls), 2)
        self.assertIn("Medicine looks weak.", calls[1]["stdin"])
        self.assertIn("neetpg", calls[1]["stdin"])

    def test_model_output_is_normalized_and_bad_output_preserves_prior(self):
        self.assertEqual(self.write(body="Original entry").returncode, 0)
        good = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": json.dumps(self.fake_analysis())},
        )
        self.assertEqual(good.returncode, 0, good.stderr.decode())
        analysis_file = self.journal() / ".omafocus" / "analysis" / "2026-12-19.json"
        before = analysis_file.read_bytes()

        self.assertEqual(self.write(body="Edited entry").returncode, 0)
        bad = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": "not json at all"},
        )
        self.assertNotEqual(bad.returncode, 0)
        self.assertEqual(bad.stdout, b"")
        self.assertIn(b"JSON", bad.stderr)
        self.assertEqual(analysis_file.read_bytes(), before)

        failure = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "fail"},
        )
        self.assertNotEqual(failure.returncode, 0)
        self.assertIn(b"model unavailable", failure.stderr)
        self.assertEqual(analysis_file.read_bytes(), before)

        weird = self.fake_analysis(
            mood=99, studyHours=999, questionsDone=-3, neetPgScore=512, gtScore=False,
            weakSubjects=["  Weak  ", "", "weak", "x" * 300],
            tags=["#NEETPG", "  Revision ", "revision", "a" * 80],
            todos="not-a-list", personalLife=None, relationships=[],
            summary="s" * 800, profileNote="n" * 900,
        )
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": "prefix {not json} " + json.dumps(weird)},
        )
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        analysis = json.loads(result.stdout)["analysis"]
        self.assertIsNone(analysis["mood"])
        self.assertEqual(analysis["studyHours"], 168.0)
        self.assertIsNone(analysis["questionsDone"])
        self.assertEqual(analysis["neetPgScore"], "512")
        self.assertEqual(analysis["gtScore"], "")
        self.assertEqual(analysis["weakSubjects"], ["Weak", "x" * 80])
        self.assertEqual(analysis["tags"], ["NEETPG", "Revision", "a" * 40])
        self.assertEqual(analysis["todos"], [])
        self.assertEqual(len(analysis["summary"]), 400)
        self.assertEqual(len(analysis["profileNote"]), 500)

    def test_timeout_is_bounded_and_empty_entry_clears_analysis(self):
        self.assertEqual(self.write(body="Timeout entry").returncode, 0)
        started = time.monotonic()
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "sleep", "OMAFOCUS_ANALYZE_TIMEOUT": "1"},
            timeout=10,
        )
        elapsed = time.monotonic() - started
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"timed out", result.stderr)
        self.assertLess(elapsed, 5.0)

        good = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": json.dumps(self.fake_analysis())},
        )
        self.assertEqual(good.returncode, 0, good.stderr.decode())
        analysis_file = self.journal() / ".omafocus" / "analysis" / "2026-12-19.json"
        self.assertTrue(analysis_file.exists())

        self.assertEqual(self.write(body="   \n").returncode, 0)
        skipped = self.run_helper("analyze", "--date", "2026-12-19", "--model", MODEL)
        self.assertEqual(skipped.returncode, 0, skipped.stderr.decode())
        payload = json.loads(skipped.stdout)
        self.assertTrue(payload["skipped"])
        self.assertIsNone(payload["analysis"])
        self.assertFalse(analysis_file.exists())
        self.assertEqual(payload["profile"]["daysAnalyzed"], 0)

    def test_analyze_missing_entry_creates_no_directories_and_merges_config_content(self):
        missing = self.run_helper("analyze", "--date", "2026-12-19", "--model", MODEL)
        self.assertEqual(missing.returncode, 0, missing.stderr.decode())
        payload = json.loads(missing.stdout)
        self.assertTrue(payload["skipped"])
        self.assertEqual(payload["profile"]["daysAnalyzed"], 0)
        self.assertFalse(self.home.joinpath("Documents").exists())

        self.assertEqual(self.write(body="Config merge entry").returncode, 0)
        existing = {"theme": "keep", "agents": {"other": {"mode": "subagent"}}}
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={
                "FAKE_MODE": "plain", "FAKE_TEXT": json.dumps(self.fake_analysis()),
                "OPENCODE_CONFIG_CONTENT": json.dumps(existing),
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        call = json.loads(self.log.read_text().splitlines()[0])
        merged = json.loads(call["config_content"])
        self.assertEqual(merged["theme"], "keep")
        self.assertIn("other", merged["agents"])
        self.assertEqual(merged["agents"]["omafocus-journal"]["permissions"], [{"action": "*", "resource": "*", "effect": "deny"}])

    def test_error_objects_tool_events_and_empty_analyses_are_rejected(self):
        self.assertEqual(self.write(body="Rate limit test entry").returncode, 0)
        analysis_file = self.journal() / ".omafocus" / "analysis" / "2026-12-19.json"
        for payload in ('{"error":"rate limited"}', '{"summary":""}', '{"mood":null,"todos":[]}'):
            with self.subTest(payload=payload):
                result = self.run_helper(
                    "analyze", "--date", "2026-12-19", "--model", MODEL,
                    extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": payload},
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, b"")
                self.assertFalse(analysis_file.exists())
        tool = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "events", "FAKE_TOOL": "1", "FAKE_TEXT": json.dumps(self.fake_analysis())},
        )
        self.assertNotEqual(tool.returncode, 0)
        self.assertIn(b"tools", tool.stderr)
        self.assertFalse(analysis_file.exists())

        good = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": json.dumps(self.fake_analysis())},
        )
        self.assertEqual(good.returncode, 0, good.stderr.decode())
        self.assertTrue(analysis_file.exists())
        self.assertEqual(len(self.log.read_text().splitlines()), 5)

    def test_prose_selects_last_analysis_object(self):
        self.assertEqual(self.write(body="Prose test entry").returncode, 0)
        text = 'Example: {"mood":4}. Final:\n{"summary":"actual summary","studyHours":3,"tags":["pharma"]}'
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "plain", "FAKE_TEXT": text},
        )
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        analysis = json.loads(result.stdout)["analysis"]
        self.assertEqual(analysis["summary"], "actual summary")
        self.assertEqual(analysis["studyHours"], 3)
        self.assertEqual(analysis["tags"], ["pharma"])

    def test_malformed_stored_analysis_never_breaks_reads(self):
        self.assertEqual(self.write(date="2026-12-19", body="Readable entry").returncode, 0)
        meta = self.journal() / ".omafocus"
        analysis_dir = meta / "analysis"
        analysis_dir.mkdir(parents=True, exist_ok=True)
        meta.chmod(0o700)
        analysis_dir.chmod(0o700)
        bad = analysis_dir / "2026-12-18.json"
        bad.write_text('{"tags":null,"todos":5}')
        bad.chmod(0o600)
        result = self.run_helper("read", "--date", "2026-12-19")
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        payload = json.loads(result.stdout)
        self.assertEqual(payload["body"], "Readable entry")
        self.assertEqual(payload["profile"]["daysAnalyzed"], 0)

        mixed = analysis_dir / "2026-12-19.json"
        mixed.write_text(json.dumps({
            "summary": "kept summary", "tags": None, "todos": 5,
            "weakSubjects": [1, "Medicine"], "contentHash": "not-a-hash", "model": 9, "analyzedAt": "x",
            "mood": 4, "studyHours": 2,
        }))
        mixed.chmod(0o600)
        result = self.run_helper("read", "--date", "2026-12-19")
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        payload = json.loads(result.stdout)
        self.assertEqual(payload["analysis"]["summary"], "kept summary")
        self.assertEqual(payload["analysis"]["todos"], [])
        self.assertEqual(payload["analysis"]["weakSubjects"], ["Medicine"])
        self.assertEqual(payload["analysis"]["contentHash"], "")
        self.assertEqual(payload["profile"]["daysAnalyzed"], 1)
        self.assertEqual(payload["profile"]["weakSubjects"], [{"name": "Medicine", "count": 1}])

    def test_helper_termination_kills_opencode_child(self):
        self.assertEqual(self.write(body="Child cleanup entry").returncode, 0)
        env = dict(self.env)
        env.update({"FAKE_MODE": "sleep", "OMAFOCUS_ANALYZE_TIMEOUT": "30"})
        child_pid = None

        def wait_gone(pid):
            deadline = time.monotonic() + 3.0
            while time.monotonic() < deadline:
                try:
                    os.kill(pid, 0)
                    time.sleep(0.02)
                except ProcessLookupError:
                    return True
                except PermissionError:
                    return False
            return False

        for signal_name in ("term", "kill"):
            with self.subTest(signal=signal_name):
                helper = subprocess.Popen(
                    [PYTHON, "-I", "-S", str(HELPER), "analyze", "--date", "2026-12-19", "--model", MODEL],
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, cwd=str(ROOT),
                )
                try:
                    deadline = time.monotonic() + 5.0
                    while time.monotonic() < deadline:
                        lines = self.log.read_text().splitlines() if self.log.exists() else []
                        if lines:
                            last = json.loads(lines[-1])
                            if last.get("pid") and last.get("pid") != child_pid:
                                child_pid = last["pid"]
                                break
                        if helper.poll() is not None:
                            self.fail("helper exited before launching fake opencode")
                        time.sleep(0.02)
                    self.assertIsNotNone(child_pid)
                    if signal_name == "term":
                        helper.terminate()
                    else:
                        helper.kill()
                    helper.wait(timeout=4.0)
                    self.assertTrue(wait_gone(child_pid), "OpenCode child survived helper termination")
                finally:
                    if helper.poll() is None:
                        helper.kill()
                        helper.wait(timeout=2.0)
                    if child_pid:
                        try:
                            os.kill(child_pid, 9)
                        except OSError:
                            pass

    def test_failed_opencode_error_event_is_reported(self):
        self.assertEqual(self.write(body="Limit test entry").returncode, 0)
        result = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"FAKE_MODE": "failjson"},
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"Free usage limit reached", result.stderr)
        self.assertFalse((self.journal() / ".omafocus" / "analysis" / "2026-12-19.json").exists())

    def test_analysis_rejects_bad_model_and_missing_binary(self):
        self.assertEqual(self.write(body="Entry").returncode, 0)
        bad_model = self.run_helper("analyze", "--date", "2026-12-19", "--model", "bad model id")
        self.assertNotEqual(bad_model.returncode, 0)
        self.assertIn(b"model", bad_model.stderr)

        missing = self.run_helper(
            "analyze", "--date", "2026-12-19", "--model", MODEL,
            extra_env={"OMAFOCUS_OPENCODE_BIN": str(self.tmp / "nope")},
        )
        self.assertNotEqual(missing.returncode, 0)
        self.assertIn(b"OpenCode", missing.stderr)

    def test_symlinked_analysis_entry_is_not_followed(self):
        self.assertEqual(self.write(body="Entry").returncode, 0)
        meta = self.journal() / ".omafocus" / "analysis"
        meta.mkdir(parents=True)
        meta.parent.chmod(0o700)
        meta.chmod(0o700)
        victim = self.tmp / "victim.json"
        victim.write_text('{"ok":true}')
        victim.chmod(0o600)
        os.symlink(victim, meta / "2026-12-18.json")
        result = self.run_helper("read", "--date", "2026-12-18")
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.assertIsNone(json.loads(result.stdout)["analysis"])
        self.assertEqual(victim.read_text(), '{"ok":true}')


if __name__ == "__main__":
    unittest.main()
