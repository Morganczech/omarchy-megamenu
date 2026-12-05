import json
import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "install-browser-host.py"
HOST = "gruut.megamenu.json"


class InstallBrowserHostTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.firefox = self.home / ".mozilla" / "native-messaging-hosts" / HOST

    def run_host(self, *args):
        env = os.environ.copy()
        env["HOME"] = str(self.home)
        completed = subprocess.run(
            ["python3", str(SCRIPT), *args],
            env=env,
            text=True,
            capture_output=True,
            check=False,
        )
        payload = json.loads(completed.stdout) if completed.stdout.strip() else {}
        return completed.returncode, payload

    def test_register_updates_ours_and_refuses_foreign_registration(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertTrue(payload["registered"])
        original = self.firefox.read_text(encoding="utf-8")
        ours = json.loads(original)
        self.assertTrue(ours["path"].endswith("/scripts/native-host.py"))

        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8"))["path"], ours["path"])

        foreign = {
            "name": "gruut.megamenu",
            "description": "user wrapper",
            "path": "/tmp/not-megamenu-host.py",
            "type": "stdio",
            "allowed_extensions": ["someone-else@example"],
        }
        self.firefox.write_text(json.dumps(foreign), encoding="utf-8")
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertIn(str(self.firefox), payload["refused"])
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8")), foreign)

        code, payload = self.run_host("--remove", "--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertTrue(self.firefox.is_file())
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8")), foreign)

        code, status = self.run_host("--status", "--firefox-only", "--json")
        self.assertEqual(code, 0, status)
        self.assertFalse(status["registered"])

    def test_remove_deletes_only_our_regular_file(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        code, payload = self.run_host("--remove", "--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertFalse(self.firefox.exists())
        self.assertFalse(payload["registered"])

        self.firefox.parent.mkdir(parents=True, exist_ok=True)
        target = self.home / "elsewhere.json"
        target.write_text('{"name":"gruut.megamenu","path":"/tmp/other.py"}\n', encoding="utf-8")
        self.firefox.symlink_to(target)
        code, payload = self.run_host("--remove", "--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertTrue(self.firefox.is_symlink())
        self.assertTrue(target.is_file())
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertTrue(stat.S_ISLNK(self.firefox.lstat().st_mode))
        self.assertEqual(target.read_text(encoding="utf-8"), '{"name":"gruut.megamenu","path":"/tmp/other.py"}\n')


if __name__ == "__main__":
    unittest.main()
