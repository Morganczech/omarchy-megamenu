import importlib.util
import json
import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock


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

    def load_module(self):
        spec = importlib.util.spec_from_file_location("install_browser_host", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_update_rewrites_the_verified_file(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        module = self.load_module()
        manifest = json.loads(self.firefox.read_text(encoding="utf-8"))
        real_open = module.os.open

        def open_then_swap(path, flags, *args, **kwargs):
            fd = real_open(path, flags, *args, **kwargs)
            if path == str(self.firefox) and flags & os.O_RDWR:
                parked = str(self.firefox) + ".parked"
                os.rename(path, parked)
                self.firefox.write_text('{"name":"other","path":"/tmp/not-ours.py"}\n', encoding="utf-8")
                open_then_swap.parked = parked
            return fd

        with mock.patch.object(module.os, "open", side_effect=open_then_swap), \
                mock.patch.object(module.os, "replace", side_effect=AssertionError("replace")):
            result = module.write_json(str(self.firefox), manifest, False, quiet=True)
        self.assertEqual(result, str(self.firefox))
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8"))["name"], "other")
        parked = json.loads(Path(open_then_swap.parked).read_text(encoding="utf-8"))
        self.assertEqual(parked["path"], manifest["path"])

    def test_remove_stops_when_the_directory_entry_changes(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        module = self.load_module()
        host_path = json.loads(self.firefox.read_text(encoding="utf-8"))["path"]
        foreign = '{"name":"other","path":"/tmp/not-ours.py"}\n'
        real_stat = module.os.stat

        def swap_then_stat(path, *args, **kwargs):
            if kwargs.get("dir_fd") is not None:
                module.os.stat = real_stat
                os.unlink(self.firefox)
                self.firefox.write_text(foreign, encoding="utf-8")
            return real_stat(path, *args, **kwargs)

        module.os.stat = swap_then_stat
        try:
            outcome = module.remove_path(str(self.firefox), False, host_path, quiet=True)
        finally:
            module.os.stat = real_stat
        self.assertEqual(outcome, "foreign")
        self.assertEqual(self.firefox.read_text(encoding="utf-8"), foreign)


if __name__ == "__main__":
    unittest.main()
