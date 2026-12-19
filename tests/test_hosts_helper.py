"""Tests for the privileged bin/omafocus-hosts helper.

Production keeps its fixed HOSTS=/etc/hosts path and root/ownership checks
active. To run unprivileged without touching /etc/hosts, each test copies the
helper into a temporary directory and patches ONLY:
  * the fixed `HOSTS=/etc/hosts` assignment to a temporary file path, and
  * the root gate lines (`[[ ${EUID} -eq 0 ]] ...` and the
    `require_trusted_self` call) to comments.
No path override is ever passed to the production helper.
"""

import os
import shlex
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HELPER = ROOT / "bin" / "omafocus-hosts"
BEGIN = "# >>> thepathless.omafocus >>>"
END = "# <<< thepathless.omafocus <<<"
ROOT_GATE = '[[ ${EUID} -eq 0 ]] || fail "must run as root (invoke via pkexec)"'
TRUST_GATE = "if [[ ${EUID} -eq 0 ]]; then require_trusted_self; fi"


class HostsHelperTest(unittest.TestCase):
    def setUp(self):
        tmp_root = "/tmp/opencode" if os.path.isdir("/tmp/opencode") else None
        self.tmp = tempfile.TemporaryDirectory(prefix="omafocus-hosts-test-", dir=tmp_root)
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.etc = self.base / "etc"
        self.etc.mkdir()
        self.hosts = self.etc / "hosts"
        self.patched = self.base / "omafocus-hosts-test-copy"
        self.patch_helper()

    def patch_helper(self):
        source = HELPER.read_text()
        self.assertEqual(source.count("HOSTS=/etc/hosts"), 1)
        self.assertEqual(source.count(ROOT_GATE), 1)
        self.assertEqual(source.count(TRUST_GATE), 1)
        source = source.replace(
            "HOSTS=/etc/hosts", f"HOSTS={shlex.quote(str(self.hosts))}", 1
        )
        source = source.replace(ROOT_GATE, "# test copy: root gate neutralized")
        source = source.replace(TRUST_GATE, "# test copy: trusted-self gate neutralized")
        self.patched.write_text(source)

    def write_hosts(self, data: bytes):
        self.hosts.write_bytes(data)

    def run_helper(self, *args, helper=None):
        return subprocess.run(
            ["bash", str(helper or self.patched), *args],
            capture_output=True,
            text=True,
            timeout=20,
        )

    def directory_names(self):
        return sorted(p.name for p in self.etc.iterdir())

    def test_bash_syntax_and_executable(self):
        proc = subprocess.run(
            ["bash", "-n", str(HELPER)], capture_output=True, text=True, timeout=10
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertTrue(HELPER.stat().st_mode & stat.S_IXUSR)

    def test_production_helper_keeps_fixed_path_and_root_checks(self):
        source = HELPER.read_text()
        self.assertEqual(source.splitlines().count("HOSTS=/etc/hosts"), 1)
        self.assertEqual(source.splitlines().count(ROOT_GATE), 1)
        self.assertEqual(source.splitlines().count(TRUST_GATE), 1)

    def test_unprivileged_production_helper_refuses(self):
        if os.geteuid() == 0:
            self.skipTest("production helper would run as root; unprivileged check only")
        proc = subprocess.run(
            [str(HELPER), "--set", "example.com"],
            capture_output=True,
            text=True,
            timeout=10,
        )
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("must run as root", proc.stderr)

    def test_set_clear_and_idempotence_preserve_bytes_and_mode(self):
        original = (
            b"# keep this header\n"
            b"127.0.0.1 localhost\n"
            b"192.168.1.5 router.lan  # tab-free comment  \n"
            b"::1 localhost\n"
        )
        self.write_hosts(original)
        os.chmod(self.hosts, 0o640)

        expected_block = (
            "\n".join(
                [
                    BEGIN,
                    "0.0.0.0 example.com",
                    "0.0.0.0 www.example.com",
                    "0.0.0.0 test.org",
                    "0.0.0.0 www.test.org",
                    ":: example.com",
                    ":: www.example.com",
                    ":: test.org",
                    ":: www.test.org",
                    END,
                ]
            )
            + "\n"
        ).encode()

        proc = self.run_helper("--set", "example.com", "test.org")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = self.hosts.read_bytes()
        self.assertEqual(data, expected_block + original)
        self.assertEqual(stat.S_IMODE(self.hosts.stat().st_mode), 0o640)
        self.assertEqual(self.directory_names(), ["hosts"])

        # Second set is byte-identical and never duplicates the marker block
        # or host entries.
        proc = self.run_helper("--set", "example.com", "test.org")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        again = self.hosts.read_bytes()
        self.assertEqual(again, data)
        lines = again.decode().splitlines()
        self.assertEqual(lines.count(BEGIN), 1)
        self.assertEqual(lines.count(END), 1)
        self.assertEqual(lines.count("0.0.0.0 example.com"), 1)
        self.assertEqual(lines.count(":: www.example.com"), 1)
        self.assertEqual(self.directory_names(), ["hosts"])

        proc = self.run_helper("--clear")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), original)
        self.assertEqual(stat.S_IMODE(self.hosts.stat().st_mode), 0o640)
        self.assertEqual(self.directory_names(), ["hosts"])

        # Clearing an already-clean file is harmless and exact.
        proc = self.run_helper("--clear")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), original)

    def test_uppercase_normalized_and_www_deduplicated(self):
        original = b"127.0.0.1 localhost\n"
        self.write_hosts(original)
        proc = self.run_helper(
            "--set",
            "Example.COM",
            "example.com",
            "www.example.com",
            "WWW.Sub.Example.ORG",
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        expected_block = (
            "\n".join(
                [
                    BEGIN,
                    "0.0.0.0 example.com",
                    "0.0.0.0 www.example.com",
                    "0.0.0.0 www.sub.example.org",
                    ":: example.com",
                    ":: www.example.com",
                    ":: www.sub.example.org",
                    END,
                ]
            )
            + "\n"
        ).encode()
        self.assertEqual(self.hosts.read_bytes(), expected_block + original)
        self.assertNotIn(b"www.www.", self.hosts.read_bytes())

    def test_invalid_domains_reject_whole_operation(self):
        hostname = os.uname().nodename.lower()
        invalid = [
            "",
            "localhost",
            "foo.localhost",
            "printer.local",
            "printer.localdomain",
            "127.0.0.1",
            "1.2.3.4",
            "123.456",
            "999.999.999.999",
            ".example.com",
            "example.com.",
            "a..b.com",
            "-bad.com",
            "bad-.com",
            "exa_mple.com",
            "exa mple.com",
            "example.com/path",
            "example.com:80",
            "exam\tple.com",
            "exam\x1bple.com",
            "example.com\n",
            "exämple.com",
            "a" * 64 + ".com",
            ".".join(["a" * 63] * 4) + ".com",
            hostname,
            "sub." + hostname,
            "SUB." + hostname.upper(),
        ]
        sentinel = b"127.0.0.1 localhost\n"
        for domain in invalid:
            with self.subTest(domain=repr(domain)):
                self.write_hosts(sentinel)
                proc = self.run_helper("--set", "valid.example", domain)
                self.assertNotEqual(proc.returncode, 0)
                self.assertTrue(proc.stderr.strip())
                self.assertEqual(self.hosts.read_bytes(), sentinel)
                self.assertEqual(self.directory_names(), ["hosts"])

    def test_domain_count_bounds(self):
        sentinel = b"127.0.0.1 localhost\n"
        self.write_hosts(sentinel)
        proc = self.run_helper("--set")
        self.assertNotEqual(proc.returncode, 0)
        self.assertEqual(self.hosts.read_bytes(), sentinel)

        domains = [f"d{i}.example.com" for i in range(201)]
        proc = self.run_helper("--set", *domains)
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("200", proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), sentinel)
        self.assertEqual(self.directory_names(), ["hosts"])

        proc = self.run_helper("--set", *domains[:200])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = self.hosts.read_bytes()
        self.assertEqual(data.count(b"0.0.0.0 "), 400)
        self.assertEqual(data.count(b":: "), 400)
        proc = self.run_helper("--clear")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), sentinel)

    def test_damaged_markers_refused_without_modifying(self):
        cases = {
            "only-begin": f"{BEGIN}\n0.0.0.0 example.com\n".encode(),
            "only-end": f"{END}\n".encode(),
            "duplicate-begin": f"{BEGIN}\n{BEGIN}\n{END}\n".encode(),
            "duplicate-end": f"{BEGIN}\n{END}\n{END}\n".encode(),
            "two-blocks": (
                f"{BEGIN}\n0.0.0.0 example.com\n{END}\n"
                f"{BEGIN}\n0.0.0.0 test.org\n{END}\n"
            ).encode(),
            "reversed": f"{END}\n{BEGIN}\n".encode(),
        }
        for name, content in cases.items():
            for args in (("--set", "example.com"), ("--clear",)):
                with self.subTest(case=name, args=args):
                    self.write_hosts(content)
                    proc = self.run_helper(*args)
                    self.assertNotEqual(proc.returncode, 0)
                    self.assertIn("damaged", proc.stderr)
                    self.assertEqual(self.hosts.read_bytes(), content)
                    self.assertEqual(self.directory_names(), ["hosts"])

    def test_symlink_hosts_refused(self):
        target = self.base / "target-hosts"
        sentinel = b"127.0.0.1 localhost\n"
        target.write_bytes(sentinel)
        self.hosts.symlink_to(target)
        proc = self.run_helper("--set", "example.com")
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("not a regular", proc.stderr)
        self.assertTrue(self.hosts.is_symlink())
        self.assertEqual(target.read_bytes(), sentinel)

    def test_domain_length_including_www_is_bounded_to_253(self):
        self.write_hosts(b"")
        too_long = "a" * 63 + "." + "b" * 63 + "." + "c" * 63 + "." + "d" * 57 + ".com"
        self.assertEqual(len(too_long), 253)
        proc = self.run_helper("--set", too_long)
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("253", proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), b"")
        allowed = "a" * 63 + "." + "b" * 63 + "." + "c" * 63 + "." + "d" * 53 + ".com"
        self.assertEqual(len(allowed), 249)
        proc = self.run_helper("--set", allowed)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = self.hosts.read_text()
        self.assertIn("0.0.0.0 www." + allowed, data)
        self.assertLessEqual(max(len(line.split()[-1]) for line in data.splitlines() if line.startswith("0.0.0.0 ")), 253)

    def test_oversized_hosts_refused(self):
        big = b"# filler\n" * (131072 + 1)  # > 1 MiB
        self.write_hosts(big)
        proc = self.run_helper("--set", "example.com")
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("too large", proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), big)

    def test_set_refuses_output_over_bound_without_modifying(self):
        original = b"# filler\n" * (900 * 1024 // 9)
        self.write_hosts(original)
        long_domains = [
            ("d%03d" % i) + "a" * 56 + "." + "b" * 60 + "." + "c" * 60 + "." + "d" * 60 + ".com"
            for i in range(200)
        ]
        proc = self.run_helper("--set", *long_domains)
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("would exceed", proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), original)
        self.assertEqual(self.directory_names(), ["hosts"])

    def test_missing_trailing_newline_round_trip(self):
        original = b"127.0.0.1 localhost\n# no final newline"
        self.write_hosts(original)
        os.chmod(self.hosts, 0o640)
        proc = self.run_helper("--set", "example.com")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = self.hosts.read_bytes()
        self.assertTrue(data.endswith(original))
        self.assertEqual(stat.S_IMODE(self.hosts.stat().st_mode), 0o640)
        proc = self.run_helper("--clear")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), original)
        self.assertEqual(stat.S_IMODE(self.hosts.stat().st_mode), 0o640)

    def test_empty_hosts_round_trip(self):
        self.write_hosts(b"")
        proc = self.run_helper("--set", "example.com")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        lines = self.hosts.read_bytes().decode().splitlines()
        self.assertEqual(lines[0], BEGIN)
        self.assertEqual(lines[-1], END)
        self.assertEqual(lines.count(BEGIN), 1)
        self.assertEqual(lines.count(END), 1)
        proc = self.run_helper("--clear")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(self.hosts.read_bytes(), b"")

    def test_usage_errors_do_not_modify(self):
        sentinel = b"127.0.0.1 localhost\n"
        for args in ((), ("--clear", "extra"), ("--bogus",), ("--set",)):
            with self.subTest(args=args):
                self.write_hosts(sentinel)
                proc = self.run_helper(*args)
                self.assertNotEqual(proc.returncode, 0)
                self.assertTrue(proc.stderr.strip())
                self.assertEqual(self.hosts.read_bytes(), sentinel)
                self.assertEqual(self.directory_names(), ["hosts"])


if __name__ == "__main__":
    unittest.main()
